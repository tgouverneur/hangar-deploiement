// F-COQUILLE-020 : preuve d'écran (Playwright), contre la pile. Thème clair ou sombre : bascule, gardé après rechargement.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Thème clair ou sombre : bascule, gardé après rechargement', async ({ page }) => {
  await page.goto('/about');
  await page.getByRole('banner').getByRole('button', { name: 'Switch to dark theme' }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await page.reload();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await page.getByRole('banner').getByRole('button', { name: 'Switch to light theme' }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'light');
});
