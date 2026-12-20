// F-COQUILLE-053 : preuve d'écran (Playwright), contre la pile. Aucune fenêtre de promotion ni de mise à niveau (RG-COQUILLE-106).
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Aucune fenêtre de promotion ni de mise à niveau (RG-COQUILLE-106)', async ({ page }) => {
  await connecter(page);
  await page.waitForTimeout(2000);
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.getByRole('alertdialog')).toHaveCount(0);
});
