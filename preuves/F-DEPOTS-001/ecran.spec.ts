// F-DEPOTS-001 : preuve d'écran (Playwright), contre la pile. Page d'accueil « Repository settings » : liens vers les écrans
// de la section pour l'administrateur ; alice (demo-dev, sans droit d'administration des dépôts) n'y a pas accès.
import { connecter, expect, test } from '../aide-ecrans';
import { menu, titre } from '../aide-depots';

test('Repository settings : les entrées de la section ; refusées à alice', async ({ page, browser }) => {
  await connecter(page, undefined, undefined, '/admin');
  await expect(titre(page)).toHaveText('Repository settings');
  for (const lien of [/Repositories/, /Content selectors/, /Cleanup policies/, /Routing rules/]) {
    await expect(page.getByRole('main').getByRole('link', { name: lien }).first()).toBeVisible();
  }
  await page.getByRole('main').getByRole('link', { name: /Routing rules/ }).first().click();
  await expect(titre(page)).toHaveText('Routing rules');

  const autre = await (await browser.newContext()).newPage();
  await connecter(autre, 'alice', 'demo-alice-2026');
  await expect(menu(autre).getByRole('link', { name: 'Repositories', exact: true })).toHaveCount(0);
  await autre.goto('/admin/routing-rules');
  await expect(autre).toHaveURL(/\/denied$/);
});
