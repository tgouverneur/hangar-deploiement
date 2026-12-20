// F-CONTENU-005 (même parcours que F-CONTENU-009) : preuve d'écran (Playwright), contre la pile. Détail d'un dossier et « Delete folder » :
// la suppression part en arrière-plan ; ensuite le fichier du dossier n'est plus servi.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Supprimer un dossier', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-dos')));
  await envoiRaw(ctx, nom, 'docs', 'a.txt', 'a');
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/browse/${nom}`);
  await page.getByRole('treeitem', { name: 'docs' }).locator('.hds-tree__row').click();
  await page.getByRole('button', { name: 'Delete folder' }).click();
  const confirmer = page.getByRole('alertdialog', { name: 'Delete this folder?' });
  await expect(confirmer).toContainText("Every file you are allowed to delete under 'docs'");
  await confirmer.getByRole('button', { name: 'Delete folder' }).click();
  await expect(avis(page)).toContainText('Folder deletion started.');
  await expect.poll(async () => (await ctx.get(`/repository/${nom}/docs/a.txt`, { headers: basic() })).status(), { timeout: 20_000 }).toBe(404);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
