// F-COQUILLE-018 : preuve d'écran (Playwright), contre la pile. Titre de l’onglet : « <page> - Hangar ».
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Titre de l’onglet : « <page> - Hangar »', async ({ page }) => {
  await page.goto('/about');
  await expect(page).toHaveTitle('About Hangar - Hangar');
  await connecter(page, undefined, undefined, '/access/users');
  await expect(page).toHaveTitle('Users - Hangar');
});
