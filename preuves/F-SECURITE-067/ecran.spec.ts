// F-SECURITE-067 : preuve d'écran (Playwright), contre la pile. Sign in : refus affiché, mot de passe vidé ; puis connexion et message.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Sign in : refus affiché, mot de passe vidé ; puis connexion et message', async ({ page }) => {
  await page.goto('/signin');
  await page.getByLabel('Username').fill('alice');
  await page.getByLabel('Password').fill('mauvais-mot');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByRole('alert')).toBeVisible();
  await expect(page.getByLabel('Password')).toHaveValue('');
  await page.getByLabel('Password').fill('demo-alice-2026');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(message(page)).toContainText('Signed in as alice.');
});
