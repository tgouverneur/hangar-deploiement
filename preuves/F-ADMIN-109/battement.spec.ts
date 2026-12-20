// F-ADMIN-109 : battement de cœur des instances (RG-ADMIN-084) : toutes les 30 s ; chaque instance en marche a un battement de
// moins de 90 s, qui avance au battement suivant.
import { api, expect, test } from '../aide-ecrans';
import { instances } from '../aide-admin';

test('Battement de cœur des instances', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const avant = await instances(ctx);
  expect(avant).toHaveLength(2);
  for (const i of avant) {
    expect((i as unknown as { state: string }).state).toBe('running');
    expect(Date.now() - Date.parse((i as unknown as { lastHeartbeat: string }).lastHeartbeat)).toBeLessThan(90_000);
  }
  await new Promise((ok) => setTimeout(ok, 32_000));
  const apres = await instances(ctx);
  for (const i of avant) {
    const a = Date.parse((i as unknown as { lastHeartbeat: string }).lastHeartbeat);
    const b = Date.parse((apres.find((x) => x.id === i.id) as unknown as { lastHeartbeat: string }).lastHeartbeat);
    expect(b, i.name).toBeGreaterThan(a);
  }
  await ctx.dispose();
});
