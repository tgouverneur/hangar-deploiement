// preuve: seule (état commun de la pile : accès invité coupé puis rétabli)
// F-AIDE-010, F-AIDE-001 (RG-AIDE-015, confirmée par Q-AIDE-001 le 2026-12-23) : la documentation embarquée est lisible par
// quiconque voit les écrans, pages d'administration comprises, et rien depuis l'écran de connexion. Accès invité coupé :
// « Sign in » n'a ni bouton d'aide ni lien vers /help, et une page de la documentation (LDAP, administration) mène à
// « Sign in », puis s'ouvre une fois connecté. Accès invité actif : le visiteur non connecté lit cette même page, et
// « Sign in » n'a toujours aucun lien vers la documentation. Vérification AIDE, étape 7 (2026-12-23).
import { MOT_DE_PASSE, UTILISATEUR, expect, invite, test } from '../aide-ecrans';
import { horsLigne, titre } from '../aide-documentation';
import type { Page } from '@playwright/test';

async function sansAide(page: Page) {
  await expect(page.getByLabel('Username')).toBeVisible();
  await expect(page.getByRole('button', { name: 'Help for this page' })).toHaveCount(0);
  await expect(page.locator('a[href^="/help"]')).toHaveCount(0);
  await expect(page.getByRole('link', { name: 'Documentation' })).toHaveCount(0);
}

test('documentation : rien depuis « Sign in » ; invité coupé, connexion d\'abord ; invité actif, lisible sans connexion', async ({ page }) => {
  test.setTimeout(90_000);
  const dehors = await horsLigne(page);
  await invite(false);
  try {
    await page.goto('/signin');
    await sansAide(page);
    await page.goto('/help/security/ldap');
    await expect(page).toHaveURL(/\/signin\?returnTo=%2Fhelp%2Fsecurity%2Fldap$/);
    await sansAide(page);
    await page.getByLabel('Username').fill(UTILISATEUR);
    await page.getByLabel('Password').fill(MOT_DE_PASSE);
    await page.getByRole('button', { name: 'Sign in', exact: true }).click();
    await expect(page).toHaveURL(/\/help\/security\/ldap$/);
    await expect(titre(page)).toHaveText('LDAP');
  } finally {
    await invite(true);
  }
  const visiteur = await page.context().browser()!.newPage({ baseURL: process.env['BASE_URL'] });
  const dehorsVisiteur = await horsLigne(visiteur);
  await visiteur.goto('/help/security/ldap');
  await expect(titre(visiteur)).toHaveText('LDAP');
  await expect(visiteur).toHaveURL(/\/help\/security\/ldap$/);
  await expect(visiteur.getByRole('banner').getByRole('link', { name: 'Sign in' })).toBeVisible();
  await visiteur.goto('/signin');
  await sansAide(visiteur);
  await visiteur.close();
  expect(dehors).toEqual([]);
  expect(dehorsVisiteur).toEqual([]);
});
