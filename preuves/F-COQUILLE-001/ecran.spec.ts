// F-COQUILLE-001 : preuve d'écran (Playwright), contre la pile. Page de l’application : chargement puis accueil, titre de l’onglet.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Page de l’application : chargement puis accueil, titre de l’onglet', async ({ page }) => {
  await page.goto('/');
  await expect(page).toHaveTitle(/ - Hangar$/);
  await expect(page.locator('.app-boot')).toHaveCount(0);
});
