// F-SECURITE-064 : preuve d'écran (Playwright), contre la pile. Change my password : nouveau deux fois, puis mot de passe actuel dans la fenêtre de confirmation de la coquille ; le nouveau ouvre une session.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Change my password : nouveau deux fois, puis mot de passe actuel dans la fenêtre de confirmation de la coquille ; le nouveau ouvre une session', async ({ page }) => {
  const ctx = await api();
  const id = unique('e64');
  const role = unique('r64');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: role, name: 'Change own password', source: 'local', privileges: ['hangar-userschangepw'], roles: [] } })).status()).toBe(201);
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-preuve', roles: [role] } })).status()).toBe(201);
  await connecter(page, id, 'preuve-preuve', '/account');
  await page.getByRole('button', { name: 'Change password' }).click();
  const d = page.getByRole('dialog', { name: 'Change password' });
  await d.getByLabel('New password').fill('nouveau-nouveau');
  await d.getByLabel('Confirm password').fill('nouveau-nouveau');
  await d.getByRole('button', { name: 'Change password' }).click();
  const c = page.getByRole('dialog', { name: 'Confirm your password' });
  await c.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-preuve');
  await page.keyboard.press('Enter');
  await expect(c).toHaveCount(0);
  await expect(d).toHaveCount(0);
  const essai = await (await import('@playwright/test')).request.newContext({ baseURL: process.env['BASE_URL'],
    extraHTTPHeaders: { Authorization: `Basic ${Buffer.from(`${id}:nouveau-nouveau`).toString('base64')}` } });
  expect((await (await essai.get('/api/v1/session')).json()).userId).toBe(id);
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
  await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
});
