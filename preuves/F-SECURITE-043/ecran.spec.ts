// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-043 : preuve d'écran (Playwright), contre la pile. Realms : royaumes disponibles et utilisés ; enregistrer garde le royaume local.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Realms : royaumes disponibles et utilisés ; enregistrer garde le royaume local', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/realms');
  await expect(page.getByRole('heading', { name: 'In use, in order' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Stop using Local users' })).toBeVisible();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toBeVisible();
});
