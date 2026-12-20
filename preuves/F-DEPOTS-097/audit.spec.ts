// F-DEPOTS-097 : audit des règles de routage : création, modification, suppression inscrites (deux journaux lus).
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, depot, rawHosted, supprimer } from '../aide-depots';

test('Audit des règles de routage', async () => {
  const ctx = await api();
  const nom = unique('preuve-aud-route');
  const regle = { name: nom, description: 'Preuve', mode: 'BLOCK', matchers: ['^/x/.*'] };
  expect((await ctx.post('/api/v1/routing-rules', { headers: ctx.xsrf, data: regle })).status()).toBe(201);
  expect((await ctx.put(`/api/v1/routing-rules/${nom}`, { headers: ctx.xsrf, data: { ...regle, mode: 'ALLOW' } })).status()).toBe(200);
  await supprimer(ctx, `/api/v1/routing-rules/${nom}`);
  const lignes = await audit(ctx, nom);
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'updated', 'deleted']));
  await ctx.dispose();
});
