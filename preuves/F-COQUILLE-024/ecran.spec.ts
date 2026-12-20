// F-COQUILLE-024 : preuve d'écran (Playwright), contre la pile. Navigation par adresse et historique : liste → fiche → Précédent.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Navigation par adresse et historique : liste → fiche → Précédent', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/users');
  await page.getByRole('link', { name: 'alice', exact: true }).click();
  await expect(page).toHaveURL(/\/access\/users\/local\/alice$/);
  await page.goBack();
  await expect(page).toHaveURL(/\/access\/users$/);
  await page.goto('/access/users/local/bob');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('bob');
});
