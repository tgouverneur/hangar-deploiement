// F-COQUILLE-019 : preuve d'écran (Playwright), contre la pile. Modifications non enregistrées : « Leave this page? » ; Stay garde la saisie, Leave change de page.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Modifications non enregistrées : « Leave this page? » ; Stay garde la saisie, Leave change de page', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026', '/account');
  await page.getByLabel('First name').fill('Alicia');
  await page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Home' }).click();
  const d = page.getByRole('dialog', { name: 'Leave this page?' });
  await expect(d).toContainText('Your edits are not saved yet.');
  await d.getByRole('button', { name: 'Stay' }).last().click();
  await expect(page).toHaveURL(/\/account$/);
  await expect(page.getByLabel('First name')).toHaveValue('Alicia');
  await page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Home' }).click();
  await page.getByRole('dialog', { name: 'Leave this page?' }).getByRole('button', { name: 'Leave' }).click();
  await expect(page).toHaveTitle('Home - Hangar');
});
