// F-COQUILLE-017 : preuve d'écran (Playwright), contre la pile. Adresse inconnue : « Page not found », adresse gardée, lien vers l’accueil.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Adresse inconnue : « Page not found », adresse gardée, lien vers l’accueil', async ({ page }) => {
  await page.goto('/nulle-part/ici');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Page not found');
  await expect(page).toHaveURL(/\/nulle-part\/ici$/);
  await expect(page.getByRole('link', { name: 'Back to Home' })).toBeVisible();
});
