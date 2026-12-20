// F-ADMIN-066 : mesure des requêtes HTTP (RG-ADMIN-055) : une requête faite sur l'API apparaît dans les minuteries
// http.server.requests de l'instance qui l'a servie (méthode, statut, gabarit d'adresse), et son compte augmente.
import { api, expect, test } from '../aide-ecrans';

test('Mesures : requêtes HTTP instrumentées', async () => {
  const ctx = await api();
  const cle = (t: Record<string, { count: number }>) =>
    Object.entries(t).filter(([k]) => k.startsWith('http.server.requests[') && k.includes('method=GET')
      && k.includes('status=200') && k.includes('uri=/api/v1/capability-types]'));
  const avant = cle((await (await ctx.get('/api/v1/metrics/data')).json()).timers).reduce((s, [, v]) => s + v.count, 0);
  for (let i = 0; i < 6; i++) expect((await ctx.get('/api/v1/capability-types')).status()).toBe(200);
  let apres = 0;
  for (let i = 0; i < 4; i++) {
    const t = (await (await ctx.get('/api/v1/metrics/data')).json()).timers;
    const c = cle(t);
    expect(c.length).toBeGreaterThan(0);
    apres = Math.max(apres, c.reduce((s, [, v]) => s + v.count, 0));
  }
  expect(apres).toBeGreaterThan(avant);
  await ctx.dispose();
});
