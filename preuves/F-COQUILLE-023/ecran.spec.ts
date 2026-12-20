// F-COQUILLE-023 : preuve d'écran (Playwright), contre la pile. « Reload data » : relit l’état et le dit.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('« Reload data » : relit l’état et le dit', async ({ page }) => {
  await page.goto('/about');
  await page.getByRole('banner').getByRole('button', { name: 'Reload data' }).click();
  await expect(message(page)).toContainText('Data reloaded');
});
