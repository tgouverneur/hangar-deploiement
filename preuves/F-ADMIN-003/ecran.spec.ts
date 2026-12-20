// F-ADMIN-003 : preuve d'écran (Playwright), contre la pile. « Email server » : enregistrer, puis envoyer un courriel d'essai
// (reçu par Mailpit, vérifié par F-ADMIN-009) ; un port hors bornes est refusé sous son champ.
import { connecter, expect, test } from '../aide-ecrans';

test('Email server : port refusé, enregistrement, courriel d’essai', async ({ page }) => {
  await connecter(page);
  await page.goto('/settings/email');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Email server');
  await expect(page.getByRole('textbox', { name: 'Host' })).toHaveValue('mailpit');
  await page.getByLabel('Port').fill('70000');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-text-field[name="port"]')).toContainText('65535');
  await page.getByLabel('Port').fill('1025');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('Email settings saved');
  await page.getByLabel('Recipient').fill('preuve-ecran@example.org');
  await page.getByRole('button', { name: 'Send test' }).click();
  await expect(page.getByText('Test email sent.')).toBeVisible();
});
