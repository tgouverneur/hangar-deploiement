// F-SECURITE-014 : preuve d'écran (Playwright), contre la pile. Choix des privilèges d’un rôle : le filtre ne garde que ce qui correspond.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Choix des privilèges d’un rôle : le filtre ne garde que ce qui correspond', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/roles/new');
  await page.getByRole('searchbox', { name: 'Filter Privileges given' }).fill('deploy');
  await expect(page.getByRole('checkbox', { name: 'demo-deploy' })).toBeVisible();
  await expect(page.getByRole('checkbox', { name: 'demo-all-read' })).toHaveCount(0);
});
