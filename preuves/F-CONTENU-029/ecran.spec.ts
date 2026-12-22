// preuve: seule (connexion de l'administrateur : avec --workers 2, « My account: admin » absent à la connexion ; vertes en série, rattrapage F)
// F-CONTENU-029 : preuve d'écran (Playwright), contre la pile. Recherche PyPI par résumé, après un envoi twine.
// D-023 : le contenu est déposé par le protocole du format (comme le client officiel), pas par l'écran Upload ; CONTENU le
// trouve. La ligne du dépôt d'essai est la seule attendue (des restes d'autres preuves ne gênent pas).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';
import { envoyerHelm, envoyerPypi, hosted, publierNpm, pousserDocker } from '../aide-formats';

test('Recherche PyPI', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await hosted(ctx, unique('preuve-pypi'), 'pypi');
  const resume = unique('preuve-resume');
  await envoyerPypi(ctx, nom, unique('preuve-pkg'), '1.0', resume);
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'PyPI', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/pypi$/);
  await page.getByLabel('Summary', { exact: true }).fill(resume);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/search\/pypi\?/);
  await expect(page.locator('tbody tr', { hasText: nom })).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
