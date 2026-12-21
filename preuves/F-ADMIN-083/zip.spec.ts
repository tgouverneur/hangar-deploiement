// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-ADMIN-083 : support ZIP, case « Task log files » seule (RG-ADMIN-071) : log/tasks/*.log modifiés depuis moins de 24 h,
// rien d'autre. La tâche « Manual demo » (démonstration) est lancée d'abord, pour qu'un journal récent existe ; l'archive
// est demandée jusqu'à ce que les deux instances en aient fabriqué une.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : journaux de tâches récents', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const taches = (await (await ctx.get('/api/v1/tasks')).json()).items;
  const manuelle = taches.find((t: { name: string }) => t.name === 'Manual demo');
  expect(manuelle).toBeTruthy();
  expect([200, 202, 204]).toContain((await ctx.post(`/api/v1/tasks/${manuelle.id}/run`, { headers: ctx.xsrf })).status());
  await new Promise((ok) => setTimeout(ok, 3000));
  const vus = new Map<string, string[]>();
  for (let i = 0; i < 8 && vus.size < 2; i++) {
    const { entrees, instance } = await archive(ctx, { taskLogs: true });
    vus.set(instance, [...entrees.keys()]);
  }
  expect(vus.size).toBe(2);
  const tous = [...vus.values()].flat();
  expect(tous.length).toBeGreaterThan(0);
  expect(tous.every((n) => /^log\/tasks\/[^/]+\.log$/.test(n))).toBe(true);
  await ctx.dispose();
});
