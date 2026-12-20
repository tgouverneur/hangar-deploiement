// F-ADMIN-040 : preuve d'écran (Playwright), contre la pile. « Log levels » : ajouter un journaliseur (F-ADMIN-041), le voir
// dans la liste, le remettre au niveau par défaut par l'API.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Log levels : nouveau journaliseur en DEBUG', async ({ page }) => {
  const nom = `com.example.${unique('ecran').replace(/-/g, '')}`;
  await connecter(page);
  await page.goto('/operations/logging');
  await expect(page.getByText('ROOT', { exact: true })).toBeVisible();
  await page.getByRole('button', { name: 'New logger' }).click();
  const d = page.getByRole('dialog', { name: 'New logger' });
  await d.getByLabel('Logger').fill(nom);
  await d.getByLabel('Level').selectOption('DEBUG');
  await d.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText(`${nom} set to DEBUG`);
  await expect(page.getByRole('button', { name: nom, exact: true })).toBeVisible();
  const ctx = await api();
  const lu = (await (await ctx.get(`/api/v1/log-levels?q=${nom}`)).json()).items;
  expect(lu[0].level).toBe('DEBUG');
  expect((await ctx.delete(`/api/v1/log-levels/${nom}`, { headers: ctx.xsrf })).status()).toBe(204);
  await ctx.dispose();
});
