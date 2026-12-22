// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-039, cas L07 (RG-ADMIN-035, Q-ADMIN-006) : grappe gelée, marqueur demandé pour chaque instance, par le répartiteur
// sans affinité, donc tour à tour par elle et par l'autre : servi par l'instance visée, 204 et le marqueur est dans son
// hangar.log ; servi par l'autre, 503 server.read-only et le texte n'est dans aucun journal (rien de transmis). Les deux
// réponses sont exigées pour chaque instance. Hors gel, un marqueur pour l'autre instance est écrit (marqueur.hurl).
import { api, expect, unique } from '../aide-ecrans';
import { instances, journaux } from '../aide-admin';
import { degeler, geler, refusGel, test } from '../aide-gel';

test('Gel : marqueur pour l’instance qui répond écrit, pour l’autre refusé', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const liste = await instances(ctx);
  expect(liste.length, 'deux instances').toBe(2);
  const ecrits = new Map<string, string[]>(), refuses: string[] = [];
  let gele = false;
  try {
    await geler(ctx, 'preuve F-ADMIN-039 (L07)');
    gele = true;
    for (const i of liste) {
      ecrits.set(i.name, []);
      for (let k = 0; k < 8; k++) {
        const texte = unique('preuve-l07');
        const r = await ctx.post(`/api/v1/logs/instances/${i.id}/marker`, { headers: ctx.xsrf, data: { message: texte } });
        if (r.status() === 204) ecrits.get(i.name)!.push(texte);
        else { await refusGel(r, `marqueur pour ${i.name}`); refuses.push(texte); }
      }
      expect(ecrits.get(i.name)!.length, `marqueur pour ${i.name} servi par elle-même`).toBeGreaterThan(0);
      expect(ecrits.get(i.name)!.length, `marqueur pour ${i.name} servi par l'autre`).toBeLessThan(8);
    }
  } finally {
    if (gele) await degeler(ctx);
  }
  const j = await journaux(ctx, 'hangar.log');
  for (const i of liste) {
    for (const t of ecrits.get(i.name)!) expect(j.get(i.name), `${t} dans le journal de ${i.name}`).toContain(t);
  }
  for (const t of refuses) for (const [nom, texte] of j) expect(texte, `${t} refusé, absent du journal de ${nom}`).not.toContain(t);
  await ctx.dispose();
});
