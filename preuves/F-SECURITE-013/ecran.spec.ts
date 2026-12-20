// F-SECURITE-013 : preuve d'écran (Playwright), contre la pile. Delete role : confirmation, puis le rôle n’existe plus.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Delete role : confirmation, puis le rôle n’existe plus', async ({ page }) => {  const ctx = await api();
  const id = unique('r13');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id, name: 'Role ecran', description: 'avant', source: 'local', privileges: ['demo-deploy'], roles: [] } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/roles/${id}`);
  await page.getByRole('button', { name: 'Delete role' }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete role' }).click();
  await expect(message(page)).toContainText('Role Role ecran deleted');
  expect((await ctx.get(`/api/v1/security/roles/${id}`)).status()).toBe(404);
});
