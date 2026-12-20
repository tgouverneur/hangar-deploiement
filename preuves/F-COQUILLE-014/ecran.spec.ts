// F-COQUILLE-014 : preuve d'écran (Playwright), contre la pile. Contrôle d’accès : page réservée sans droit → page de refus ; menu sans l’entrée.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Contrôle d’accès : page réservée sans droit → page de refus ; menu sans l’entrée', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Users' })).toHaveCount(0);
  await page.goto('/access/users');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('You cannot open this page');
  await page.getByRole('link', { name: 'Back to Home' }).click();
  await expect(page).toHaveTitle('Home - Hangar');
});
