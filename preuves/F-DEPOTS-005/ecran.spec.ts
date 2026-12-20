// F-DEPOTS-005 : preuve d'écran (Playwright), contre la pile. Choix de la recette : les 20 couples format et genre offerts
// par le serveur (GET /repository-recipes), chacun mène à son formulaire.
import { api, connecter, expect, test } from '../aide-ecrans';
import { titre } from '../aide-depots';

test('Choose a format and kind : toutes les recettes du serveur', async ({ page }) => {
  const ctx = await api();
  const recettes = (await (await ctx.get('/api/v1/repository-recipes')).json()).items as { format: string; kind: string }[];
  expect(recettes.length).toBe(20);
  await connecter(page, undefined, undefined, '/admin/repositories');
  await page.getByRole('link', { name: 'New repository' }).click();
  await expect(titre(page)).toHaveText('Choose a format and kind');
  for (const r of recettes) {
    await expect(page.getByRole('link', { name: new RegExp(`^${r.format} \\(${r.kind}\\)`) })).toBeVisible();
  }
  await page.getByRole('link', { name: /^pypi \(group\)/ }).click();
  await expect(titre(page)).toHaveText('New pypi group repository');
  await ctx.dispose();
});
