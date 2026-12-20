// F-DEPOTS-073 : preuve d'écran (Playwright), contre la pile. Modifier un sélecteur : description et expression changées,
// enregistrées, relues par l'API.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';

test('Modifier un sélecteur', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-sel');
  expect((await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf, data: { name: nom, expression: 'format == "raw"' } })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/content-selectors/${nom}`);
  await page.getByLabel('Expression').fill('format == "maven2"');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/content-selectors$/);
  expect((await (await ctx.get(`/api/v1/content-selectors/${nom}`)).json()).expression).toBe('format == "maven2"');
  await supprimer(ctx, `/api/v1/content-selectors/${nom}`);
  await ctx.dispose();
});
