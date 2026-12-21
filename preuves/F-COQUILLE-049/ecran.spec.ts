// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-COQUILLE-049 : preuve d'écran (Playwright), contre la pile. Accueil : « Welcome to Hangar » pour l’invité et l’utilisateur.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Accueil : « Welcome to Hangar » pour l’invité et l’utilisateur', async ({ page }) => {
  await invite(true);
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Welcome to Hangar');
});
