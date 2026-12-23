// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-035 : audit du gel en lecture seule (RG-ADMIN-029) : la demande de gel et sa levée sont inscrites (domaine
// « freeze ») dans le journal d'audit. Le gel est toujours levé à la fin.
import { api, expect, test, unique, UTILISATEUR } from '../aide-ecrans';
import { audit } from '../aide-admin';

test('Audit : gel et levée', async () => {
  const ctx = await api();
  const raison = unique('preuve-035');
  const debut = new Date().toISOString().replace('T', ' ').slice(0, 19);
  expect((await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: raison } })).status()).toBe(200);
  expect((await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf })).status()).toBe(200);
  await new Promise((ok) => setTimeout(ok, 5000));
  const gel = await audit(ctx, raison);
  expect(gel.map((l) => `${l.domain}/${l.type}`)).toEqual(['freeze/freeze']);
  const leve = (await audit(ctx, '"domain":"freeze"')).filter((l) => l.type === 'release' && l.timestamp >= debut);
  expect(leve.length).toBeGreaterThan(0);
  expect(leve[0].initiator).toMatch(new RegExp(`^${UTILISATEUR.replace(/\./g, '\\.')}/`));
  await ctx.dispose();
});
