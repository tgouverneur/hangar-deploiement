// F-SECURITE-002 : preuve d'écran (Playwright), contre la pile. Users : la liste montre les comptes de la démonstration ; le filtre garde ceux qui commencent par le texte.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Users : la liste montre les comptes de la démonstration ; le filtre garde ceux qui commencent par le texte', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/users');
  for (const u of ['alice', 'bob', 'carol']) await expect(page.getByRole('link', { name: u, exact: true })).toBeVisible();
  // Vague 3 : l'en-tête a sa recherche rapide (F-CONTENU-020) ; le filtre de la liste est désigné par son nom.
  await page.getByRole('searchbox', { name: 'User ID starts with', exact: true }).fill('ca');
  await expect(page.getByRole('link', { name: 'carol', exact: true })).toBeVisible();
  await expect(page.getByRole('link', { name: 'alice', exact: true })).toHaveCount(0);
});
