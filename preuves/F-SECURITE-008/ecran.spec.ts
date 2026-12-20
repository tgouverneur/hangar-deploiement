// F-SECURITE-008 : preuve d'écran (Playwright), contre la pile. Change password d’un autre : nouveau mot de passe deux fois, puis son propre mot de passe dans la fenêtre de confirmation de la coquille ; le nouveau ouvre une session.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Change password d’un autre : nouveau mot de passe deux fois, puis son propre mot de passe dans la fenêtre de confirmation de la coquille ; le nouveau ouvre une session', async ({ page }) => {  const ctx = await api();
  const id = unique('e8');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-preuve', roles: ['demo-dev'] } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/users/local/${id}`);
  await page.getByRole('button', { name: 'Change password' }).click();
  const d = page.getByRole('dialog', { name: 'Change password' });
  await d.getByLabel('New password').fill('nouveau-nouveau');
  await d.getByLabel('Confirm password').fill('nouveau-nouveau');
  await d.getByRole('button', { name: 'Change password' }).click();
  const c = page.getByRole('dialog', { name: 'Confirm your password' });
  await c.getByRole('textbox', { name: 'Password', exact: true }).fill(process.env['HANGAR_MOT_DE_PASSE'] ?? '');
  await page.keyboard.press('Enter');
  await expect(c).toHaveCount(0);
  await expect(d).toHaveCount(0);
  const essai = await (await import('@playwright/test')).request.newContext({ baseURL: process.env['BASE_URL'],
    extraHTTPHeaders: { Authorization: `Basic ${Buffer.from(`${id}:nouveau-nouveau`).toString('base64')}` } });
  expect((await (await essai.get('/api/v1/session')).json()).userId).toBe(id);
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
});
