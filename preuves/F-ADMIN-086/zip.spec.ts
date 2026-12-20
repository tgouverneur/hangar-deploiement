// F-ADMIN-086 : support ZIP, cases « Metrics » et « Thread dump » (RG-ADMIN-069) : info/metrics.json (registre, version
// 4.0.0, mesures de l'instance) et info/threads.txt (vidage des fils).
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : mesures et vidage des fils', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const m = await archive(ctx, { metrics: true });
  expect([...m.entrees.keys()]).toEqual(['info/metrics.json']);
  const j = JSON.parse(m.entrees.get('info/metrics.json')!.toString());
  expect(j.version).toBe('4.0.0');
  expect(Object.keys(j)).toEqual(['version', 'gauges', 'counters', 'histograms', 'meters', 'timers']);
  expect(Object.keys(j.gauges).some((k) => k.startsWith(`readonly.enabled[instance=${m.instance}`))).toBe(true);
  const f = await archive(ctx, { threadDump: true });
  expect([...f.entrees.keys()]).toEqual(['info/threads.txt']);
  expect(f.entrees.get('info/threads.txt')!.toString()).toMatch(/^"[^"]+" id=\d+ state=[A-Z_]+/m);
  await ctx.dispose();
});
