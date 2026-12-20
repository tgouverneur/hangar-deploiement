// F-ADMIN-068 : preuve d'écran (Playwright), contre la pile. « System information » de l'instance, et son téléchargement.
import { connecter, expect, test } from '../aide-ecrans';

test('System information : sections et lien de téléchargement', async ({ page }) => {
  await connecter(page);
  await page.goto('/operations/system-information');
  await expect(page.getByRole('heading', { name: 'hangar-status' })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'hangar-node' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Download (JSON)' })).toHaveAttribute('href', /system-information\/instances\/[0-9A-F]+\?download=true/);
});
