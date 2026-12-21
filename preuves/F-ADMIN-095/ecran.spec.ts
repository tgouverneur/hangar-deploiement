// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-095 : preuve d'écran (Playwright), contre la pile. « Nodes » : les deux instances ; mode lecture seule activé puis
// désactivé (F-ADMIN-098, F-ADMIN-099), lu par l'API.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Nodes : deux instances, lecture seule activée puis désactivée', async ({ page }) => {
  await connecter(page);
  await page.goto('/operations/nodes');
  await expect(page.getByText('backend-1').first()).toBeVisible();
  await expect(page.getByText('backend-2').first()).toBeVisible();
  await expect(page.getByText('This instance', { exact: true })).toBeVisible();
  await page.getByRole('button', { name: 'Turn on read-only mode' }).click();
  await page.getByRole('dialog', { name: 'Turn on read-only mode?' }).getByRole('button', { name: 'Turn on read-only mode' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('Read-only mode is on');
  const ctx = await api();
  expect((await (await ctx.get('/api/v1/read-only')).json()).frozen).toBe(true);
  await page.getByRole('button', { name: 'Turn off read-only mode' }).click();
  await page.getByRole('dialog').getByRole('button', { name: /Turn off/ }).click();
  await expect(page.getByRole('button', { name: 'Turn on read-only mode' })).toBeVisible();
  expect((await (await ctx.get('/api/v1/read-only')).json()).frozen).toBe(false);
  await ctx.dispose();
  // La levée est vue par les deux instances en 5 s au plus (D-009).
  await new Promise((ok) => setTimeout(ok, 5000));
});
