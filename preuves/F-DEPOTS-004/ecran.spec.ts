// F-DEPOTS-004 : preuve d'écran (Playwright), contre la pile. Copier l'adresse d'un dépôt : la fenêtre la montre, prête à
// copier, et Entrée la ferme. L'adresse est celle que rend l'API.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Repositories : copier l’adresse de demo-raw', async ({ page }) => {
  const ctx = await api();
  const lu = await (await ctx.get('/api/v1/repositories/demo-raw')).json();
  await connecter(page, undefined, undefined, '/admin/repositories');
  await page.getByRole('button', { name: 'Copy the address of demo-raw' }).click();
  const copie = page.getByRole('dialog', { name: /to copy, then Enter/ });
  await expect(copie).toContainText('Point your tools at this address to use the repository.');
  await expect(copie.getByRole('textbox')).toHaveValue(lu.url);
  expect(lu.url).toMatch(/\/repository\/demo-raw\/$/);
  await page.keyboard.press('Enter');
  await expect(copie).toHaveCount(0);
  await ctx.dispose();
});
