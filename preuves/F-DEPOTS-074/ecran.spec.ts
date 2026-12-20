// F-DEPOTS-074 : preuve d'écran (Playwright), contre la pile. Supprimer un sélecteur après confirmation ; l'API rend 404.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis } from '../aide-depots';

test('Supprimer un sélecteur', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-sel');
  expect((await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf, data: { name: nom, expression: 'format == "raw"' } })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/content-selectors/${nom}`);
  await page.getByRole('button', { name: 'Delete', exact: true }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).click();
  await expect(avis(page)).toContainText(nom);
  expect((await ctx.get(`/api/v1/content-selectors/${nom}`)).status()).toBe(404);
  await ctx.dispose();
});
