// F-COQUILLE-052 : preuve d'écran (Playwright), contre la pile. Centre d’usage : visible pour l’administrateur, absent pour alice.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Centre d’usage : visible pour l’administrateur, absent pour alice', async ({ page }) => {
  await connecter(page);
  await expect(page.getByRole('region', { name: 'Usage' })).toBeVisible();
  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(page.getByRole('heading', { name: 'Welcome to Hangar' })).toBeVisible();
  await expect(page.getByRole('region', { name: 'Usage' })).toHaveCount(0);
});
