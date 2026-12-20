// F-CONTENU-008 : preuve d'écran (Playwright), contre la pile. Supprimer un fichier depuis son détail : confirmation, message ;
// il n'est plus servi.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Supprimer un fichier', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-supf')));
  await envoiRaw(ctx, nom, 'docs', 'a.txt', 'a');
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/browse/${nom}?path=docs/a.txt`);
  await page.getByRole('button', { name: 'Delete file' }).click();
  await page.getByRole('alertdialog', { name: 'Delete this file?' }).getByRole('button', { name: 'Delete file' }).click();
  await expect(avis(page)).toContainText('File /docs/a.txt deleted.');
  expect((await ctx.get(`/repository/${nom}/docs/a.txt`, { headers: basic() })).status()).toBe(404);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
