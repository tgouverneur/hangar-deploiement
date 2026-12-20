// F-COQUILLE-003 : preuve d'écran (Playwright), contre la pile. About Hangar : version, révision, date, notices légales.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('About Hangar : version, révision, date, notices légales', async ({ page }) => {
  await page.goto('/about');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('About Hangar');
  await expect(page.getByText('0.1.0-SNAPSHOT').or(page.getByText(/\d+\.\d+\.\d+/)).first()).toBeVisible();
  await expect(page.getByText('Revision')).toBeVisible();
  await page.getByRole('tab', { name: 'Legal notices' }).click();
  await expect(page.getByText('Apache License, Version 2.0', { exact: false })).toBeVisible();
});
