// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-COQUILLE-015 : preuve d'écran (Playwright), contre la pile. Page de départ : accueil si l’invité est permis, sinon « Sign in ».
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Page de départ : accueil si l’invité est permis, sinon « Sign in »', async ({ page }) => {
  await invite(true);
  await page.goto('/');
  await expect(page).toHaveTitle('Home - Hangar');
  await invite(false);
  await page.goto('/');
  await expect(page).toHaveURL(/\/signin$/);
  await invite(true);
});
