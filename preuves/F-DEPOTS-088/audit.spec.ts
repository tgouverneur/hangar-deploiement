// F-DEPOTS-088 : audit des politiques de nettoyage : création, modification, suppression inscrites (deux journaux lus).
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, depot, rawHosted, supprimer } from '../aide-depots';

test('Audit des politiques de nettoyage', async () => {
  const ctx = await api();
  const nom = unique('preuve-aud-net');
  expect((await ctx.post('/api/v1/cleanup-policies', { headers: ctx.xsrf, data: { name: nom, format: 'raw', criteria: { publishedMoreThanDays: 30 } } })).status()).toBe(201);
  expect((await ctx.put(`/api/v1/cleanup-policies/${nom}`, { headers: ctx.xsrf, data: { format: 'raw', criteria: { publishedMoreThanDays: 40 } } })).status()).toBe(200);
  await supprimer(ctx, `/api/v1/cleanup-policies/${nom}`);
  const lignes = await audit(ctx, nom);
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'updated', 'deleted']));
  await ctx.dispose();
});
