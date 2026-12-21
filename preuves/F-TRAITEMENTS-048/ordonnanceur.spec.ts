// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-048 : capacité « Task scheduler » (système) : désactivée, aucune tâche ne démarre (409
// traitements.scheduler.paused, sur les deux instances en 5 s) ; réactivée, la tâche démarre. Rétablie à la fin.
import { api, expect, test, unique } from '../aide-ecrans';

test('Task scheduler : désactivé, les tâches ne démarrent pas', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const cap = (await (await ctx.get('/api/v1/capabilities')).json()).items.find((c: { typeId: string }) => c.typeId === 'scheduling.scheduler');
  expect(cap.system).toBe(true);
  const t = await (await ctx.post('/api/v1/tasks', { headers: ctx.xsrf, data: {
    kind: 'blobstore.metrics.reconcile', name: unique('p48'), enabled: true, properties: { blobstoreName: 'default' },
    frequency: { kind: 'on-demand', utcOffset: '+00:00' } } })).json();
  try {
    expect((await ctx.put(`/api/v1/capabilities/${cap.id}`, { headers: ctx.xsrf, data: { enabled: false, properties: {} } })).status()).toBe(200);
    await new Promise((ok) => setTimeout(ok, 5000));
    for (let i = 0; i < 2; i++) {
      const r = await ctx.post(`/api/v1/tasks/${t.id}/run`, { headers: ctx.xsrf });
      expect(r.status()).toBe(409);
      expect((await r.json()).code).toBe('traitements.scheduler.paused');
    }
  } finally {
    expect((await ctx.put(`/api/v1/capabilities/${cap.id}`, { headers: ctx.xsrf, data: { enabled: true, properties: {} } })).status()).toBe(200);
  }
  await expect.poll(async () => (await ctx.post(`/api/v1/tasks/${t.id}/run`, { headers: ctx.xsrf })).status(), { timeout: 6000 }).toBe(200);
  await expect.poll(async () => (await (await ctx.get(`/api/v1/tasks/${t.id}`)).json()).lastRun?.outcome, { timeout: 10_000 }).toBe('succeeded');
  await ctx.delete(`/api/v1/tasks/${t.id}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
