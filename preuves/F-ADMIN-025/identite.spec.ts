// F-ADMIN-025 : capacité « Instance identity » (node.identity), créée automatiquement au démarrage (RG-ADMIN-025) : une seule,
// active ; son type est listé ; sa fiche se lit.
import { api, expect, test } from '../aide-ecrans';

test('Capacités : identité de l’instance créée automatiquement', async () => {
  const ctx = await api();
  const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items.filter((c: { typeId: string }) => c.typeId === 'node.identity');
  expect(liste).toHaveLength(1);
  expect(liste[0]).toMatchObject({ enabled: true, state: 'active' });
  const fiche = await ctx.get(`/api/v1/capabilities/${liste[0].id}`);
  expect(fiche.status()).toBe(200);
  expect((await fiche.json()).kind).toBe('Instance identity');
  const types = (await (await ctx.get('/api/v1/capability-types')).json()).items;
  expect(types.find((t: { id: string }) => t.id === 'node.identity')?.name).toBe('Instance identity');
  await ctx.dispose();
});
