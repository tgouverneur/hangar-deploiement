// F-ADMIN-059 : contrôle de santé « Thread deadlocks » (RG-ADMIN-059) : sain sans message quand aucun fil n'est bloqué, sur
// chaque instance ; le vidage des fils (GET /metrics/threads) ne montre aucun interblocage.
import { api, expect, test } from '../aide-ecrans';
import { controle } from '../aide-admin';

test('Santé : détecteur d’interblocage', async () => {
  const ctx = await api();
  const r = await controle(ctx, 'Thread deadlocks');
  expect(r).toHaveLength(2);
  for (const c of r) expect(c).toMatchObject({ healthy: true, message: null });
  const fils = await ctx.get('/api/v1/metrics/threads');
  expect(fils.status()).toBe(200);
  expect(await fils.text()).not.toMatch(/deadlock/i);
  await ctx.dispose();
});
