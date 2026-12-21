// F-COQUILLE-050 : actions rapides de l'accueil (RG-COQUILLE-100, RG-COQUILLE-101 ; C51). Au plus trois, dans l'ordre Health,
// Cleanup, Browse, Search, Connect a client, selon les droits : l'administrateur a Health, Cleanup, Browse ; alice (demo-dev)
// a Browse, Search, Connect a client ; aucune action vers l'extérieur. Chaque action mène à sa page.
import { connecter, expect, test } from '../aide-ecrans';

test('Actions rapides : trois au plus, selon les droits', async ({ page }) => {
  await connecter(page);
  const actions = page.getByRole('region', { name: 'Quick actions' });
  await expect(actions.getByRole('listitem').locator('strong')).toHaveText(['Health', 'Cleanup', 'Browse']);
  await expect(actions.locator('a[href^="http"]')).toHaveCount(0);
  await actions.getByRole('link', { name: /Cleanup/ }).click();
  await expect(page).toHaveURL(/cleanup/);
  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await page.evaluate(() => localStorage.removeItem('hangar.connectDismissed'));
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(actions.getByRole('listitem').locator('strong')).toHaveText(['Browse', 'Search', 'Connect a client']);
  await actions.getByRole('link', { name: /Search/ }).click();
  await expect(page).toHaveURL(/\/search/);
});
