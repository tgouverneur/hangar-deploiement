// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-ADMIN-112 : relancer une phase (bounce, RG-SOCLE-036) : PUT /lifecycle/bounce TASKS redescend puis remonte la phase sur
// l'instance qui répond, qui finit en TASKS et l'écrit dans son journal (« Entering phase TASKS » après la demande) ; phase
// inconnue refusée en 400. KERNEL n'est pas essayé (il arrête l'instance).
import { api, expect, test } from '../aide-ecrans';
import { journaux } from '../aide-admin';

test('Cycle de vie : relancer la phase TASKS', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  expect((await ctx.put('/api/v1/lifecycle/bounce', { headers: ctx.xsrf, data: { phase: 'BOGUS' } })).status()).toBe(400);
  const avant = await journaux(ctx, 'hangar.log');
  const r = await ctx.put('/api/v1/lifecycle/bounce', { headers: ctx.xsrf, data: { phase: 'TASKS' } });
  expect(r.status()).toBe(200);
  expect((await r.json()).phase).toBe('TASKS');
  const qui = r.headers()['x-hangar-instance'];
  const n = (t: string) => t.split('\n').filter((l) => l.includes(` ${qui} `) && l.includes('Entering phase TASKS')).length;
  const apres = await journaux(ctx, 'hangar.log');
  const ajout = apres.get(qui)!.slice(Math.max(0, apres.get(qui)!.indexOf(avant.get(qui)!.slice(-300)) + 300));
  expect(n(ajout)).toBeGreaterThanOrEqual(1);
  for (let i = 0; i < 4; i++) expect((await (await ctx.get('/api/v1/lifecycle/phase')).json()).phase).toBe('TASKS');
  await ctx.dispose();
});
