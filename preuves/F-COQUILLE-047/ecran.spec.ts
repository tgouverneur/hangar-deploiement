// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-COQUILLE-047 : preuve d'écran (Playwright), contre la pile. En-tête : « Sign in » sans utilisateur ; compte de l’utilisateur connecté vers My account.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('En-tête : « Sign in » sans utilisateur ; compte de l’utilisateur connecté vers My account', async ({ page }) => {
  await invite(true);
  await page.goto('/');
  await expect(page.getByRole('banner').getByRole('link', { name: 'Sign in' })).toBeVisible();
  await connecter(page, 'alice', 'demo-alice-2026');
  await page.getByRole('banner').getByRole('link', { name: 'My account: alice' }).click();
  await expect(page).toHaveURL(/\/account$/);
});
