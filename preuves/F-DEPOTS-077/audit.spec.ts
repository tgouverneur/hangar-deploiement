// F-DEPOTS-077 : audit des sélecteurs de contenu : création, modification, suppression inscrites (deux journaux lus).
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, depot, rawHosted, supprimer } from '../aide-depots';

test('Audit des sélecteurs', async () => {
  const ctx = await api();
  const nom = unique('preuve-aud-sel');
  expect((await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf, data: { name: nom, expression: 'format == "raw"' } })).status()).toBe(201);
  expect((await ctx.put(`/api/v1/content-selectors/${nom}`, { headers: ctx.xsrf, data: { expression: 'format == "maven2"' } })).status()).toBe(200);
  await supprimer(ctx, `/api/v1/content-selectors/${nom}`);
  const lignes = await audit(ctx, nom);
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'updated', 'deleted']));
  await ctx.dispose();
});
