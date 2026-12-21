// F-CONTENU-056 : preuve d'écran (Playwright), contre la pile. Recherche par étiquette (critère « Tag » de la recherche
// avancée) et étiquettes d'un composant dans son détail, avec un lien vers l'étiquette ; l'étiquette retirée par l'API,
// la recherche ne trouve plus rien.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, envoiMaven, mavenHosted, supprimer } from '../aide-depots';

test('Recherche par étiquette, étiquettes du composant', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-tag')));
  const a = unique('preuve-tag-art');
  await envoiMaven(ctx, nom, 'com.example', a, '1.0');
  const etiquette = unique('preuve-etiquette');
  expect((await ctx.post('/api/v1/tags', { headers: ctx.xsrf, data: { name: etiquette } })).status()).toBe(201);
  expect((await ctx.post(`/api/v1/tags/${etiquette}/components?repository=${nom}`, { headers: ctx.xsrf })).status()).toBe(200);
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Advanced', exact: true }).click();
  await page.getByRole('combobox').filter({ hasText: 'Choose a criterion' }).selectOption({ label: 'Tag' });
  await page.getByRole('textbox', { name: 'Tag' }).fill(etiquette);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(new RegExp(`tag=${etiquette}`));
  const ligne = page.locator('tbody tr', { hasText: nom });
  await expect(ligne).toHaveCount(1);
  await ligne.getByRole('link', { name: a }).click();
  await expect(page).toHaveURL(new RegExp(`/components/${nom}/`));
  await expect(page.locator('#main').getByRole('link', { name: etiquette, exact: true })).toBeVisible();
  expect((await ctx.delete(`/api/v1/tags/${etiquette}/components?repository=${nom}`, { headers: ctx.xsrf })).status()).toBe(200);
  await page.goto(`/search/advanced?tag=${etiquette}`);
  await expect(page.locator('tbody tr', { hasText: nom })).toHaveCount(0);
  await ctx.delete(`/api/v1/tags/${etiquette}`, { headers: ctx.xsrf });
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
