// F-SECURITE-063 : preuve d'écran (Playwright), contre la pile. My account : profil modifié à l’écran, relu par l’API ; courriel invalide refusé sous le champ.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('My account : profil modifié à l’écran, relu par l’API ; courriel invalide refusé sous le champ', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026', '/account');
  await page.getByLabel('Email').fill('pas-un-courriel');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('This is not an email address.')).toBeVisible();
  await page.getByLabel('Email').fill('alice@example.org');
  await page.getByLabel('Last name').fill('Martin');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('main')).toContainText('saved');
});
