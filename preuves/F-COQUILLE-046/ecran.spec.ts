// F-COQUILLE-046 : preuve d'écran (Playwright), contre la pile. Aide : le bouton d’aide de l’en-tête ouvre About Hangar.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Aide : le bouton d’aide de l’en-tête ouvre About Hangar', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('banner').getByRole('link', { name: 'Help: about Hangar' }).click();
  await expect(page).toHaveURL(/\/about$/);
});
