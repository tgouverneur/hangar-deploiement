// F-COQUILLE-005 : preuve d'écran (Playwright), contre la pile. Se déconnecter depuis My account : retour à l'accueil,
// « You are signed out. » affiché (effacé à tort par la coquille jusqu'à la vérification de la vague 2), plus de session.
import { connecter, expect, test } from '../aide-ecrans';

test('Se déconnecter : message « You are signed out. » et session fermée', async ({ page }) => {
  await connecter(page);
  await page.getByRole('banner').getByRole('link', { name: /My account/ }).click();
  await expect(page).toHaveURL(/\/account$/);
  await page.getByRole('button', { name: /Sign out/ }).first().click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('You are signed out.');
  await expect(page.getByRole('banner').getByRole('link', { name: /My account/ })).toHaveCount(0);
  const session = await (await page.request.get('/api/v1/session')).json();
  expect(session.authenticated).toBe(false);
});
