// F-SECURITE-016 : preuve d'écran (Playwright), contre la pile. Privileges : liste des privilèges, intégrés et créés.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Privileges : liste des privilèges, intégrés et créés', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/privileges');
  await expect(page.getByRole('table', { name: 'Privileges' })).toBeVisible();
  await page.getByRole('searchbox', { name: 'Filter' }).fill('demo-');
  await expect(page.getByRole('link', { name: 'demo-deploy', exact: true })).toBeVisible();
  await expect(page.getByRole('link', { name: 'demo-all-read', exact: true })).toBeVisible();
});
