// preuve: seule (état commun de la pile : accès invité coupé puis rétabli)
// F-COQUILLE-015 : accès invité coupé, une page réservée demandée sans connexion (RG-COQUILLE-041, RG-COQUILLE-043 ; C23) :
// « Sign in », puis, une fois connecté, la page demandée ; déjà connecté, la page « Sign in » mène à l'accueil (C26).
import { MOT_DE_PASSE, UTILISATEUR, expect, invite, test } from '../aide-ecrans';

test('Page réservée sans connexion : « Sign in », puis retour à la page demandée', async ({ page }) => {
  test.setTimeout(60_000);
  await invite(false);
  try {
    await page.goto('/admin/repositories');
    await expect(page).toHaveURL(/\/signin/);
    await page.getByLabel('Username').fill(UTILISATEUR);
    await page.getByLabel('Password').fill(MOT_DE_PASSE);
    await page.getByRole('button', { name: 'Sign in', exact: true }).click();
    await expect(page).toHaveURL(/\/admin\/repositories$/);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Repositories');
    await page.goto('/signin');
    await expect(page.getByRole('heading', { name: 'Welcome to Hangar' })).toBeVisible();
  } finally {
    await invite(true);
  }
});
