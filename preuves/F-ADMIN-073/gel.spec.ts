// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-073, cas Z08 (RG-ADMIN-068, Q-ADMIN-006) : grappe gelée, archive demandée pour chaque instance par le répartiteur
// sans affinité, donc tour à tour par elle et par l'autre : servie par l'instance visée, 202, l'archive est fabriquée et
// sa carte « ready » est la même vue des deux instances ; servie par l'autre, 503 server.read-only et rien n'est lancé
// (la carte garde la dernière archive). Les deux réponses sont exigées pour chaque instance. « Pour toutes » (instanceId
// null) : 503 à chaque fois. Après la levée du gel, chaque archive du gel se télécharge, par l'une et l'autre instance.
import { api, expect } from '../aide-ecrans';
import { instances } from '../aide-admin';
import { attendrePrete, cartes, degeler, geler, pause, refusGel, test } from '../aide-gel';

const TOUT = { systemInformation: true, threadDump: false, configuration: true, security: false, logs: true, taskLogs: false,
  auditLogs: false, metrics: false, jmx: false, limitFileSizes: true, limitZipSize: true, archivedLogsDays: 0 };

test('Gel : archive pour l’instance qui répond fabriquée, pour l’autre et pour toutes refusée', async () => {
  test.setTimeout(420_000);
  const ctx = await api();
  const liste = await instances(ctx);
  expect(liste.length, 'deux instances').toBe(2);
  const faites = new Map<string, string>();
  let gele = false;
  try {
    await geler(ctx, 'preuve F-ADMIN-073 (Z08)');
    gele = true;
    for (const i of liste) {
      let derniere = (await cartes(ctx)).get(i.id)?.name ?? null;
      let refus = 0, fabriquees = 0;
      for (let k = 0; k < 8 && (refus === 0 || fabriquees === 0); k++) {
        const r = await ctx.post('/api/v1/support-zips', { headers: ctx.xsrf, data: { ...TOUT, instanceId: i.id } });
        if (r.status() === 202) {
          derniere = await attendrePrete(ctx, i.id, derniere);
          fabriquees++;
        } else {
          await refusGel(r, `archive pour ${i.name}`);
          refus++;
        }
      }
      expect(fabriquees, `archive de ${i.name} demandée à elle-même`).toBeGreaterThan(0);
      expect(refus, `archive de ${i.name} demandée à l'autre`).toBeGreaterThan(0);
      await pause(3000);
      for (let k = 0; k < 4; k++) {
        const z = (await cartes(ctx)).get(i.id);
        expect({ nom: z?.name, etat: z?.status }, `carte de ${i.name}, rien lancé par les refus (lecture ${k + 1})`)
          .toEqual({ nom: derniere, etat: 'ready' });
      }
      faites.set(i.name, derniere!);
    }
    const avant = await cartes(ctx);
    for (let k = 0; k < 4; k++) {
      await refusGel(await ctx.post('/api/v1/support-zips', { headers: ctx.xsrf, data: { ...TOUT, instanceId: null } }), 'pour toutes');
    }
    await pause(2000);
    const apres = await cartes(ctx);
    for (const i of liste) expect(apres.get(i.id)?.name, `pour toutes : rien de lancé sur ${i.name}`).toBe(avant.get(i.id)?.name);
  } finally {
    if (gele) await degeler(ctx);
  }
  for (const [qui, nom] of faites) {
    for (let k = 0; k < 2; k++) {
      const f = await ctx.get(`/api/v1/support-zips/${nom}/file`, { timeout: 120_000 });
      expect(f.status(), `archive du gel de ${qui} téléchargée après le dégel`).toBe(200);
      expect(f.headers()['content-type']).toContain('application/zip');
    }
  }
  await ctx.dispose();
});
