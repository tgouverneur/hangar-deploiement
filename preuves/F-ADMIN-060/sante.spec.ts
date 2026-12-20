// F-ADMIN-060 : enregistrement des contrôles de santé (RG-ADMIN-048, RG-ADMIN-053, Q-ADMIN-005) : chaque instance exécute la
// même liste, triée par nom, avec les contrôles d'ADMIN ; plus de contrôle « Scripting » (E-ADMIN-004).
import { api, expect, test } from '../aide-ecrans';
import { instances } from '../aide-admin';

test('Santé : contrôles enregistrés, sans Scripting', async () => {
  const ctx = await api();
  const listes: string[][] = [];
  for (const i of await instances(ctx)) {
    const noms = (await (await ctx.get(`/api/v1/health/${i.id}`)).json()).checks.map((c: { name: string }) => c.name);
    expect(noms).toEqual([...noms].sort((a: string, b: string) => a.localeCompare(b)));
    expect(noms).toEqual(expect.arrayContaining(['Encryption key', 'Re-encryption', 'Processors', 'Read-only mode',
      'Thread deadlocks', 'Initial administrator password']));
    expect(noms.some((n: string) => /script/i.test(n))).toBe(false);
    listes.push(noms);
  }
  expect(listes).toHaveLength(2);
  expect(listes[0]).toEqual(listes[1]);
  await ctx.dispose();
});
