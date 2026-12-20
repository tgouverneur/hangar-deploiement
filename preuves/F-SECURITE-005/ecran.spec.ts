// F-SECURITE-005 : preuve d'écran (Playwright), contre la pile. Edit user : identifiant figé ; nom changé à l’écran, relu par l’API.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Edit user : identifiant figé ; nom changé à l’écran, relu par l’API', async ({ page }) => {  const ctx = await api();
  const id = unique('e5');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-2026-mot', roles: ['demo-dev'] } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/users/local/${id}`);
  await expect(page.getByLabel('User ID')).not.toBeEditable();
  await page.getByLabel('Last name').fill('Changé');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText(`User ${id} saved`);
  expect((await (await ctx.get(`/api/v1/security/users/local/${id}`)).json()).lastName).toBe('Changé');
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
});
