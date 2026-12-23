// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit)
// F-ADMIN-028 : plus de capacité « Onboarding wizard » (X-014, RG-ADMIN-115, E-ADMIN-008) : jamais créée ; une ligne d'une
// base d'avant X-014 reste, invisible et sans effet. Ni listée, ni offerte, ni acceptée par l'API ; plus d'opération
// /onboarding (404). L'installation neuve (aucune ligne) est vue par exigences/X-014-ADMIN/setup-admin.py (scenario).
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Capacités : plus d’assistant de premier démarrage', async () => {
  const ctx = await api();
  const { entrees } = await archive(ctx, { configuration: true });
  const lignes = JSON.parse(entrees.get('work/db/capabilities.json')!.toString()).filter((c: { type: string }) => c.type === 'onboarding-wizard');
  expect(lignes.length).toBeLessThanOrEqual(1);
  const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(liste.some((c: { typeId: string }) => c.typeId === 'onboarding-wizard')).toBe(false);
  const types = (await (await ctx.get('/api/v1/capability-types')).json()).items;
  expect(types.some((t: { id: string }) => t.id === 'onboarding-wizard')).toBe(false);
  const refus = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'onboarding-wizard', properties: {} } });
  expect([400, 404]).toContain(refus.status());
  expect((await ctx.get('/api/v1/onboarding')).status()).toBe(404);
  const etat = (await (await ctx.get('/api/v1/ui/state')).json()).values ?? {};
  expect('onboardingRequired' in etat).toBe(false);
  expect('initialPasswordFile' in etat).toBe(false);
  await ctx.dispose();
});
