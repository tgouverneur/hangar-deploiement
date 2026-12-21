// preuve: seule (état commun de la pile : accès invité coupé ou rétabli)
// F-SECURITE-066 : preuve d'écran (Playwright), contre la pile. Login (D-022) : écran plein, jamais une fenêtre ; invité coupé : toute page y mène puis y revient.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Login (D-022) : écran plein, jamais une fenêtre ; invité coupé : toute page y mène puis y revient', async ({ page }) => {
  await invite(false);
  await page.goto('/');
  await expect(page).toHaveURL(/\/signin$/);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Sign in to Hangar');
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.getByRole('banner')).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Continue as guest' })).toHaveCount(0);
  await page.goto('/access/users');
  await expect(page).toHaveURL(/\/signin\?returnTo=%2Faccess%2Fusers$/);
  await page.getByLabel('Username').fill(process.env['HANGAR_UTILISATEUR'] ?? '');
  await page.getByLabel('Password').fill(process.env['HANGAR_MOT_DE_PASSE'] ?? '');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page).toHaveURL(/\/access\/users$/);
  await invite(true);
});
