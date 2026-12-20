// F-COQUILLE-054 : preuve d'écran (Playwright), contre la pile. Groupes du menu d’administration : Access pour l’administrateur ; aucun pour alice.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Groupes du menu d’administration : Access pour l’administrateur ; aucun pour alice', async ({ page }) => {
  await connecter(page);
  await expect(page.getByRole('navigation', { name: 'Main' }).getByRole('heading', { name: 'Access' })).toBeVisible();
  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(page.getByRole('navigation', { name: 'Main' }).getByRole('heading', { name: 'Access' })).toHaveCount(0);
});
