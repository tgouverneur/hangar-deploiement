// F-SECURITE-007 : preuve d'écran (Playwright), contre la pile. Delete user : confirmation, puis l’utilisateur n’existe plus ; pas de suppression de soi-même.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Delete user : confirmation, puis l’utilisateur n’existe plus ; pas de suppression de soi-même', async ({ page }) => {  const ctx = await api();
  const id = unique('e7');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-preuve', roles: ['demo-dev'] } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/users/local/${id}`);
  await page.getByRole('button', { name: 'Delete user' }).click();
  await expect(page.getByRole('alertdialog')).toContainText(`Delete user ${id}?`);
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete user' }).click();
  await expect(message(page)).toContainText(`User ${id} deleted`);
  expect((await ctx.get(`/api/v1/security/users/local/${id}`)).status()).toBe(404);
  // L'administrateur connecté (compte de la pile : créé par le setup sur une pile neuve, X-014) ne peut se supprimer.
  const moi = process.env['HANGAR_UTILISATEUR'] || 'admin';
  await page.goto(`/access/users/local/${moi}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(moi);
  await expect(page.getByRole('button', { name: 'Delete user' })).toHaveCount(0);
});
