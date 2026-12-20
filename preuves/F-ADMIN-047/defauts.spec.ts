// F-ADMIN-047 : niveaux par défaut des composants (RG-ADMIN-042) : listés sans surcharge, ROOT INFO, org.apache.commons WARN,
// javax.management, sun.rmi, org.apache.http INFO, org.apache.http.wire ERROR ; « Restore default levels » y revient
// (une surcharge posée sur org.apache.http disparaît).
import { api, expect, test } from '../aide-ecrans';

test('Niveaux par défaut des composants', async () => {
  const ctx = await api();
  const lire = async () => Object.fromEntries(((await (await ctx.get('/api/v1/log-levels?size=100')).json()).items as
    { name: string; level: string; overridden: boolean }[]).map((l) => [l.name, l]));
  const attendus: Record<string, string> = { ROOT: 'INFO', 'org.apache.commons': 'WARN', 'javax.management': 'INFO',
    'sun.rmi': 'INFO', 'org.apache.http': 'INFO', 'org.apache.http.wire': 'ERROR' };
  const n = await lire();
  for (const [nom, niveau] of Object.entries(attendus)) expect(n[nom], nom).toMatchObject({ level: niveau, overridden: false });
  expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: 'org.apache.http', level: 'TRACE' } })).status()).toBe(200);
  expect((await lire())['org.apache.http']).toMatchObject({ level: 'TRACE', overridden: true });
  expect((await ctx.delete('/api/v1/log-levels/org.apache.http', { headers: ctx.xsrf })).status()).toBeLessThan(300);
  expect((await lire())['org.apache.http']).toMatchObject({ level: 'INFO', overridden: false });
  await ctx.dispose();
});
