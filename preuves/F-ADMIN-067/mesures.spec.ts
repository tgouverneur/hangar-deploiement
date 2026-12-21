// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-067 : métrique « lecture seule » (RG-ADMIN-055) : jauges readonly.enabled, readonly.pending et readonly.freezeTime
// de l'instance ; 0 hors gel, 1 pendant le gel de la grappe, 0 après la levée. Le gel est toujours levé à la fin.
import { api, expect, test } from '../aide-ecrans';

test('Mesures : jauge de lecture seule', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const jauge = async () => {
    const g = (await (await ctx.get('/api/v1/metrics/data')).json()).gauges as Record<string, { value: number }>;
    const e = Object.entries(g).filter(([k]) => k.startsWith('readonly.enabled['));
    expect(e).toHaveLength(1);
    for (const n of ['readonly.pending[', 'readonly.freezeTime[']) expect(Object.keys(g).some((k) => k.startsWith(n))).toBe(true);
    return e[0][1].value;
  };
  expect(await jauge()).toBe(0);
  expect((await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: 'preuve 067' } })).status()).toBe(200);
  try {
    await new Promise((ok) => setTimeout(ok, 5000));
    for (let i = 0; i < 4; i++) expect(await jauge()).toBe(1);
  } finally {
    expect((await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf })).status()).toBe(200);
  }
  await new Promise((ok) => setTimeout(ok, 5000));
  for (let i = 0; i < 4; i++) expect(await jauge()).toBe(0);
  await ctx.dispose();
});
