// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-SECURITE-068 : preuve d'écran (Playwright), contre la pile. Continue as guest (D-022) : proposé si l’invité est permis ; « Sign in » mène au même écran plein, « Continue as guest » ramène à la page.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Continue as guest (D-022) : proposé si l’invité est permis ; « Sign in » mène au même écran plein, « Continue as guest » ramène à la page', async ({ page }) => {
  await invite(true);
  await page.goto('/about');
  await page.getByRole('banner').getByRole('link', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin\?returnTo=%2Fabout$/);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await page.getByRole('button', { name: 'Continue as guest' }).click();
  await expect(page).toHaveURL(/\/about$/);
  await expect(page.getByRole('banner').getByRole('link', { name: 'Sign in' })).toBeVisible();
});
