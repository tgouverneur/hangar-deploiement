// F-SECURITE-004 : preuve d'écran (Playwright), contre la pile. Create local user : créé à l’écran, relu par l’API.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Create local user : créé à l’écran, relu par l’API', async ({ page }) => {
  const id = unique('e4');
  await connecter(page, undefined, undefined, '/access/users/new');
  await page.getByLabel('User ID').fill(id);
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Ecran');
  await page.getByLabel('Email').fill('essai@example.org');
  await page.getByLabel('Status').selectOption({ label: 'Active' });
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-2026-mot');
  await page.getByLabel('Confirm password').fill('preuve-2026-mot');
  await page.getByRole('checkbox', { name: 'Developers (demo-dev)' }).check();
  await page.getByRole('button', { name: 'Create user' }).click();
  await expect(message(page)).toContainText(`User ${id} created`);
  await expect(page).toHaveURL(/\/access\/users$/);
  const ctx = await api();
  const lu = await ctx.get(`/api/v1/security/users/local/${id}`);
  expect(lu.status()).toBe(200);
  expect((await lu.json()).roles).toEqual(['demo-dev']);
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
});
