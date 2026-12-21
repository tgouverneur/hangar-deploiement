// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-ADMIN-028 : capacité interne « Onboarding wizard » (RG-ADMIN-026) : créée automatiquement et active (export
// capabilities du support ZIP), mais ni listée ni acceptée par l'API ; l'assistant n'est plus requis sur cette pile déjà
// mise en service (GET /onboarding).
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Capacités : assistant de premier démarrage, type interne', async () => {
  const ctx = await api();
  const { entrees } = await archive(ctx, { configuration: true });
  const lignes = JSON.parse(entrees.get('work/db/capabilities.json')!.toString()).filter((c: { type: string }) => c.type === 'onboarding-wizard');
  expect(lignes).toHaveLength(1);
  expect(lignes[0].active).toBe(true);
  const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(liste.some((c: { typeId: string }) => c.typeId === 'onboarding-wizard')).toBe(false);
  const types = (await (await ctx.get('/api/v1/capability-types')).json()).items;
  expect(types.some((t: { id: string }) => t.id === 'onboarding-wizard')).toBe(false);
  const refus = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'onboarding-wizard', properties: {} } });
  expect([400, 404]).toContain(refus.status());
  expect((await (await ctx.get('/api/v1/onboarding')).json()).required).toBe(false);
  await ctx.dispose();
});
