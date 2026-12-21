// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-049 : audit des tâches : planification (« scheduled »), départ, fin et suppression d'une tâche inscrits au journal d'audit.
import { api, expect, test, unique } from '../aide-ecrans';

test('Audit des tâches', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const t = await (await ctx.post('/api/v1/tasks', { headers: ctx.xsrf, data: {
    kind: 'blobstore.metrics.reconcile', name: unique('p49'), enabled: true, properties: { blobstoreName: 'default' },
    frequency: { kind: 'on-demand', utcOffset: '+00:00' } } })).json();
  await ctx.post(`/api/v1/tasks/${t.id}/run`, { headers: ctx.xsrf });
  await expect.poll(async () => (await (await ctx.get(`/api/v1/tasks/${t.id}`)).json()).lastRun?.outcome, { timeout: 10_000 }).toBe('succeeded');
  expect((await ctx.delete(`/api/v1/tasks/${t.id}`, { headers: ctx.xsrf })).status()).toBe(204);
  let tout = '';
  for (const i of (await (await ctx.get('/api/v1/logs/instances')).json()).items) {
    tout += await (await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=audit/audit.log&last=102400`)).text();
  }
  const lignes = tout.split('\n').filter((l) => l.includes(t.id)).map((l) => JSON.parse(l));
  expect(lignes.length).toBeGreaterThanOrEqual(2);
  expect(lignes.map((l) => l.domain)).toContain('tasks');
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['scheduled', 'started', 'finished', 'deleted']));
  await ctx.dispose();
});
