// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-070, cas L07 (RG-ADMIN-061, Q-ADMIN-006) : grappe gelée, informations système demandées pour chaque instance, par
// le répartiteur sans affinité, donc tour à tour par elle et par l'autre : servies par l'instance visée, 200 et le rapport
// est le sien (hangar-node.node-id) ; servies par l'autre, 503 server.read-only (rien de demandé). Les deux réponses sont
// exigées pour chaque instance. Après la levée du gel, le rapport de chaque instance est rendu quelle que soit celle qui
// répond.
import { api, expect } from '../aide-ecrans';
import { instances } from '../aide-admin';
import { degeler, geler, refusGel, test } from '../aide-gel';

test('Gel : informations système de l’instance qui répond rendues, de l’autre refusées', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const liste = await instances(ctx);
  expect(liste.length, 'deux instances').toBe(2);
  let gele = false;
  try {
    await geler(ctx, 'preuve F-ADMIN-070 (L07)');
    gele = true;
    for (const i of liste) {
      let rendus = 0, refus = 0;
      for (let k = 0; k < 6; k++) {
        const r = await ctx.get(`/api/v1/system-information/instances/${i.id}`, { timeout: 60_000 });
        if (r.status() === 200) {
          expect((await r.json())['hangar-node']['node-id'], `rapport de ${i.name}`).toBe(i.id);
          rendus++;
        } else { await refusGel(r, `informations système de ${i.name}`); refus++; }
      }
      expect(rendus, `rapport de ${i.name} servi par elle-même`).toBeGreaterThan(0);
      expect(refus, `rapport de ${i.name} demandé par l'autre`).toBeGreaterThan(0);
    }
  } finally {
    if (gele) await degeler(ctx);
  }
  for (const i of liste) {
    for (let k = 0; k < 2; k++) {
      const r = await ctx.get(`/api/v1/system-information/instances/${i.id}`, { timeout: 60_000 });
      expect(r.status(), `après le dégel, rapport de ${i.name}`).toBe(200);
      expect((await r.json())['hangar-node']['node-id']).toBe(i.id);
    }
  }
  await ctx.dispose();
});
