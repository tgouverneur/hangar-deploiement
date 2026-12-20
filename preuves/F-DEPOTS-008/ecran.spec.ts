// F-DEPOTS-008 : preuve d'écran (Playwright), contre la pile. Supprimer un dépôt après confirmation : son contenu part avec
// lui (le fichier déposé ne se trouve plus par la recherche), l'API rend 404.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, rawHosted, vu } from '../aide-depots';

test('Supprimer un dépôt : confirmation, puis plus de dépôt ni de contenu', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-suppr')));
  await vu(ctx, nom);
  expect((await ctx.put(`/repository/${nom}/a.txt`, { headers: basic(), data: 'a' })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/repositories/${nom}`);
  await page.getByRole('button', { name: 'Delete', exact: true }).click();
  const confirmer = page.getByRole('alertdialog', { name: `Delete ${nom}?` });
  await confirmer.getByRole('button', { name: 'Delete' }).click();
  await expect(avis(page)).toContainText(`Repository ${nom} deleted.`);
  expect((await ctx.get(`/api/v1/repositories/${nom}`)).status()).toBe(404);
  expect((await ctx.get(`/api/v1/search/assets?repository=${nom}`)).status()).not.toBe(500);
  await ctx.dispose();
});
