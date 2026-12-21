// F-COQUILLE-044 : entrée « Settings » de l'origine (ouvrir le premier écran d'administration visible) : dans Hangar, couverte
// par les sections Repositories, Access et Operations du menu unique (RG-COQUILLE-056, choix de l'équipe de ecarts.md). Un
// utilisateur qui n'a qu'un droit d'administration (lecture des serveurs LDAP) voit la seule section Access, et son entrée
// mène à la page permise ; alice, sans droit d'administration, n'en voit aucune.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { menu, sections } from '../aide-coquille-menu';

test('Administration : seules les sections permises, première page visible', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const role = unique('r44');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: role, name: role, description: 'Preuve', source: 'local', privileges: ['hangar-ldap-read'], roles: [] } })).status()).toBe(201);
  const id = unique('e44');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Menu', email: 'essai@example.org', status: 'active',
    password: 'preuve-ecran-44', roles: [role] } })).status()).toBe(201);
  try {
    await connecter(page, id, 'preuve-ecran-44');
    await expect(sections(page)).toContainText(['Access']);
    for (const absente of ['Repositories', 'Operations']) await expect(sections(page).filter({ hasText: absente })).toHaveCount(0);
    await expect(menu(page).getByRole('link', { name: 'Users', exact: true })).toHaveCount(0);
    await menu(page).getByRole('button', { name: 'Sign-in', exact: true }).click();
    await menu(page).getByRole('link', { name: 'LDAP', exact: true }).click();
    await expect(page).toHaveURL(/\/access\/ldap$/);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('LDAP');
  } finally {
    await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
    await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
    await ctx.dispose();
  }
});
