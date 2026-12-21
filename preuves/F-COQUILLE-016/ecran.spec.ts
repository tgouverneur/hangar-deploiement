// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-COQUILLE-016 : preuve d'écran (Playwright), contre la pile. Après déconnexion depuis une page réservée : retour à l’accueil.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Après déconnexion depuis une page réservée : retour à l’accueil', async ({ page }) => {
  await invite(true);
  await connecter(page, undefined, undefined, '/access/users');
  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await expect(page).toHaveTitle('Home - Hangar');
});
