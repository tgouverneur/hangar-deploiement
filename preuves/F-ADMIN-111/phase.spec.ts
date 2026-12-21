// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-ADMIN-111 : changer la phase du cycle de vie (RG-ADMIN-085, RG-SOCLE-037) : phase inconnue (ou OFF) refusée en 400 ;
// PUT /lifecycle/phase CAPABILITIES ne vaut que pour l'instance qui répond (en-tête X-Hangar-Instance) : elle quitte TASKS,
// l'autre y reste ; remise en TASKS, elle y revient (« Entering phase TASKS » dans son journal). Les deux instances sont
// toujours remises en TASKS à la fin.
import { api, expect, test } from '../aide-ecrans';
import { journaux } from '../aide-admin';

test('Cycle de vie : changer la phase d’une instance', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  for (const phase of ['BOGUS', 'OFF']) {
    expect((await ctx.put('/api/v1/lifecycle/phase', { headers: ctx.xsrf, data: { phase } })).status(), phase).toBe(400);
  }
  const r = await ctx.put('/api/v1/lifecycle/phase', { headers: ctx.xsrf, data: { phase: 'CAPABILITIES' } });
  expect(r.status()).toBe(200);
  const descendue = r.headers()['x-hangar-instance'];
  expect(descendue).toMatch(/^backend-[12]$/);
  expect((await r.json()).phase).toBe('CAPABILITIES');
  const phases = new Map<string, Set<string>>();
  try {
    for (let i = 0; i < 8; i++) {
      const g = await ctx.get('/api/v1/lifecycle/phase');
      const qui = g.headers()['x-hangar-instance'];
      if (!phases.has(qui)) phases.set(qui, new Set());
      phases.get(qui)!.add((await g.json()).phase);
    }
    expect([...phases.get(descendue)!]).toEqual(['CAPABILITIES']);
    const autre = [...phases.keys()].find((k) => k !== descendue)!;
    expect([...phases.get(autre)!]).toEqual(['TASKS']);
  } finally {
    const remises = new Set<string>();
    for (let i = 0; i < 20 && remises.size < 2; i++) {
      const p = await ctx.put('/api/v1/lifecycle/phase', { headers: ctx.xsrf, data: { phase: 'TASKS' } });
      expect(p.status()).toBe(200);
      expect((await p.json()).phase).toBe('TASKS');
      remises.add(p.headers()['x-hangar-instance']);
    }
    expect(remises.size).toBe(2);
  }
  const journal = (await journaux(ctx, 'hangar.log')).get(descendue)!;
  expect(journal.slice(journal.lastIndexOf('Entering phase TASKS') - 200)).toContain('Entering phase TASKS');
  await ctx.dispose();
});
