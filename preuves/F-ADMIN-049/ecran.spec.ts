// F-ADMIN-049 : preuve d'écran (Playwright), contre la pile. « Status » : les contrôles de santé de l'instance, et le choix
// d'une autre instance de la grappe (F-ADMIN-050).
import { connecter, expect, test } from '../aide-ecrans';

test('Status : contrôles de santé des deux instances', async ({ page }) => {
  await connecter(page);
  await page.goto('/operations/status');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.getByText('Processors', { exact: true })).toBeVisible();
  await expect(page.getByText('Thread deadlocks', { exact: true })).toBeVisible();
  await expect(page.getByRole('button', { name: 'backend-1' })).toBeVisible();
  await page.getByRole('button', { name: 'backend-2' }).click();
  await expect(page).toHaveURL(/instance=/);
  await expect(page.getByText('Scheduler', { exact: true })).toBeVisible();
});
