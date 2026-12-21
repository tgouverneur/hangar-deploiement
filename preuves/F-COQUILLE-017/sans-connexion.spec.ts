// preuve: seule (état commun de la pile : accès invité coupé puis rétabli)
// F-COQUILLE-017 : adresse inconnue sans connexion (Q-COQUILLE-007 ; C64, C65 ; RG-COQUILLE-043, RG-COQUILLE-046). Accès
// invité coupé : « Sign in », puis « Page not found » à l'adresse demandée une fois connecté.
import { MOT_DE_PASSE, UTILISATEUR, expect, invite, test } from '../aide-ecrans';

test('Adresse inconnue, invité coupé : connexion, puis « Page not found » à la même adresse', async ({ page }) => {
  test.setTimeout(60_000);
  await invite(false);
  try {
    await page.goto('/nulle-part');
    await expect(page).toHaveURL(/\/signin/);
    await expect(page.getByRole('heading', { name: 'Page not found' })).toHaveCount(0);
    await page.getByLabel('Username').fill(UTILISATEUR);
    await page.getByLabel('Password').fill(MOT_DE_PASSE);
    await page.getByRole('button', { name: 'Sign in', exact: true }).click();
    await expect(page).toHaveURL(/\/nulle-part$/);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Page not found');
    await expect(page.getByText('Nothing lives at this address. It may have moved or been removed.')).toBeVisible();
    await expect(page.getByRole('link', { name: 'Back to Home' })).toBeVisible();
  } finally {
    await invite(true);
  }
});
