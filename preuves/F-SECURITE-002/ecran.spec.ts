// F-SECURITE-002 : preuve d'écran (Playwright), contre la pile. Users : la liste montre les comptes de la démonstration ; le filtre garde ceux qui commencent par le texte.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Users : la liste montre les comptes de la démonstration ; le filtre garde ceux qui commencent par le texte', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/users');
  for (const u of ['alice', 'bob', 'carol']) await expect(page.getByRole('link', { name: u, exact: true })).toBeVisible();
  await page.getByRole('searchbox').first().fill('ca');
  await expect(page.getByRole('link', { name: 'carol', exact: true })).toBeVisible();
  await expect(page.getByRole('link', { name: 'alice', exact: true })).toHaveCount(0);
});
