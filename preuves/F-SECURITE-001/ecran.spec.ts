// F-SECURITE-001 : preuve d'écran (Playwright), contre la pile. Security : les entrées des écrans de sécurité visibles pour l’administrateur ; rien pour alice.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Security : les entrées des écrans de sécurité visibles pour l’administrateur ; rien pour alice', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access');
  const main = page.getByRole('main');
  await expect(main.getByRole('heading', { level: 1 })).toHaveText('Access');
  for (const e of ['Users', 'Roles', 'Privileges', 'Realms', 'Anonymous access']) await expect(main.getByRole('link', { name: e, exact: true })).toBeVisible();
  await page.getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Users' })).toHaveCount(0);
});
