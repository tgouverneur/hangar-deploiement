// preuve: seule (connexion de l'administrateur : avec --workers 2, « My account: admin » absent à la connexion ; vertes en série, rattrapage F)
// F-CONTENU-028 : preuve d'écran (Playwright), contre la pile. Recherche npm par mot-clé, après un npm publish.
// D-023 : le contenu est déposé par le protocole du format (comme le client officiel), pas par l'écran Upload ; CONTENU le
// trouve. La ligne du dépôt d'essai est la seule attendue (des restes d'autres preuves ne gênent pas).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';
import { envoyerHelm, envoyerPypi, hosted, publierNpm, pousserDocker } from '../aide-formats';

test('Recherche npm', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await hosted(ctx, unique('preuve-npm'), 'npm');
  const mot = unique('preuve-mot');
  await publierNpm(ctx, nom, { name: unique('preuve-paquet'), version: '1.0.0', description: 'Preuve', keywords: [mot],
    license: 'Apache-2.0', author: 'Preuve <preuve@example.org>' });
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'npm', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/npm$/);
  await page.getByLabel('Keywords', { exact: true }).fill(mot);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/search\/npm\?/);
  await expect(page.locator('tbody tr', { hasText: nom })).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
