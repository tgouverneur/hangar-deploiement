// F-ADMIN-090 : support ZIP, case « Security configuration » seule (RG-ADMIN-070) : work/db/security.json (utilisateurs,
// rôles, privilèges), sans aucune empreinte de mot de passe.
import { api, expect, test, UTILISATEUR } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : export de la sécurité, sans mot de passe', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees } = await archive(ctx, { security: true });
  expect([...entrees.keys()]).toEqual(['work/db/security.json']);
  const s = JSON.parse(entrees.get('work/db/security.json')!.toString());
  expect(Object.keys(s)).toEqual(expect.arrayContaining(['users', 'roles', 'privileges', 'user_roles']));
  expect(s.users.map((u: { id: string }) => u.id)).toContain(UTILISATEUR);
  for (const u of s.users) expect(Object.keys(u).some((k) => /passe|password|hash/i.test(k))).toBe(false);
  expect(entrees.get('work/db/security.json')!.toString()).not.toMatch(/\$2[aby]\$|\{bcrypt\}|\$argon2/);
  await ctx.dispose();
});
