// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-050 : un journal par exécution de tâche (log/<instance>/tasks/<type>-<horodatage>.log), lisible dans Logs,
// qui nomme la tâche et sa fin ; F-TRAITEMENTS-053 : édition de ces journaux.
import { api, expect, test, unique } from '../aide-ecrans';

test('Journal d’une exécution de tâche', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const t = await (await ctx.post('/api/v1/tasks', { headers: ctx.xsrf, data: {
    kind: 'blobstore.metrics.reconcile', name: unique('p50'), enabled: true, properties: { blobstoreName: 'default' },
    frequency: { kind: 'on-demand', utcOffset: '+00:00' } } })).json();
  expect((await ctx.post(`/api/v1/tasks/${t.id}/run`, { headers: ctx.xsrf })).status()).toBe(200);
  await expect.poll(async () => (await (await ctx.get(`/api/v1/tasks/${t.id}`)).json()).lastRun?.outcome, { timeout: 10_000 }).toBe('succeeded');
  let trouve = '';
  for (const i of (await (await ctx.get('/api/v1/logs/instances')).json()).items) {
    const fichiers = (await (await ctx.get(`/api/v1/logs/instances/${i.id}/files?size=100&q=blobstore.metrics.reconcile`)).json()).items;
    for (const f of fichiers.filter((x: { name: string }) => x.name.startsWith('tasks/blobstore.metrics.reconcile-'))) {
      const txt = await (await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=${encodeURIComponent(f.name)}&from=0`)).text();
      if (txt.includes(`id=${t.id}`)) trouve = txt;
    }
  }
  expect(trouve).toContain(`name=${t.name}`);
  expect(trouve).toContain('Task finished');
  await ctx.delete(`/api/v1/tasks/${t.id}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
