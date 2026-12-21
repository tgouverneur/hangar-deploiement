// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-014 : API, arrêter une tâche (POST /api/v1/tasks/{id}/stop ; RG-TRAITEMENTS-032, RG-TRAITEMENTS-034,
// RG-TRAITEMENTS-040 ; cas T27, T28). Tâche en attente : 409 traitements.task.not-running « Task {id} has no run in
// progress. » ; sans jeton anti-CSRF : 403 ; tâche en cours (déplacement de 1 000 fichiers) : 200 « stopping », puis
// dernier résultat « stopped » lu de n'importe quelle instance ; arrêtée, un nouvel arrêt rend 409 ; relancée, la tâche
// reprend et finit « succeeded », tous les fichiers lisibles. Inconnue : 404.
import { api, expect, test } from '../aide-ecrans';
import { basic } from '../aide-depots';
import { attendreTache, deplacementLong, retirer } from '../aide-traitements';

test('API des tâches : arrêter une tâche en cours', async () => {
  test.setTimeout(240_000);
  const ctx = await api();
  const d = await deplacementLong(ctx);

  let r = await ctx.post(`/api/v1/tasks/${d.tache}/stop`, { headers: ctx.xsrf });
  expect(r.status()).toBe(409);
  let p = await r.json();
  expect(p.code).toBe('traitements.task.not-running');
  expect(p.detail).toBe(`Task ${d.tache} has no run in progress.`);
  expect((await ctx.post('/api/v1/tasks/00000000-0000-4000-8000-000000000000/stop', { headers: ctx.xsrf })).status()).toBe(404);

  expect((await ctx.post(`/api/v1/tasks/${d.tache}/run`, { headers: ctx.xsrf })).status()).toBe(200);
  await attendreTache(ctx, d.tache, (t) => t.state === 'running', 10_000);
  r = await ctx.post(`/api/v1/tasks/${d.tache}/stop`);
  expect(r.status()).toBe(403);
  r = await ctx.post(`/api/v1/tasks/${d.tache}/stop`, { headers: ctx.xsrf });
  expect(r.status(), await r.text()).toBe(200);
  expect(['stopping', 'scheduled']).toContain((await r.json()).state);

  const arretee = await attendreTache(ctx, d.tache, (t) => t.lastRun?.outcome === 'stopped' && t.state === 'scheduled');
  expect(arretee.lastRun.durationMs).toBeLessThan(14_000);
  // Lu deux fois de suite (le répartiteur alterne les instances) : même résultat.
  expect((await (await ctx.get(`/api/v1/tasks/${d.tache}`)).json()).lastRun.outcome).toBe('stopped');
  r = await ctx.post(`/api/v1/tasks/${d.tache}/stop`, { headers: ctx.xsrf });
  expect(r.status()).toBe(409);
  expect((await r.json()).code).toBe('traitements.task.not-running');

  // Relancée : le déplacement reprend là où il s'était arrêté et finit.
  expect((await ctx.post(`/api/v1/tasks/${d.tache}/run`, { headers: ctx.xsrf })).status()).toBe(200);
  const finie = await attendreTache(ctx, d.tache, (t) => t.lastRun?.outcome === 'succeeded' && t.state === 'scheduled', 90_000);
  expect(finie.lastRun.durationMs).toBeGreaterThanOrEqual(0);
  // Les fichiers, déplacés avant et après l'arrêt, sont tous lisibles.
  for (const i of [0, 499, 999]) {
    const f = await ctx.get(`/repository/${d.nom}/lot/${Math.floor(i / 100)}/f-${i}.txt`, { headers: basic() });
    expect(f.status()).toBe(200);
    expect(await f.text()).toBe(`fichier ${i}`);
  }
  await retirer(ctx, d);
  await ctx.dispose();
});
