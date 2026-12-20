// F-COQUILLE-022 : preuve d'écran (Playwright), contre la pile. Messages : succès en tête de page, refus du serveur sous le champ.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Messages : succès en tête de page, refus du serveur sous le champ', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026', '/account');
  await expect(message(page)).toContainText('Signed in as alice.');
  await page.getByLabel('Email').fill('pas-un-courriel');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('This is not an email address.')).toBeVisible();
});
