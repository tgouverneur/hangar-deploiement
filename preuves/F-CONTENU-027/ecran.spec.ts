// preuve: seule (connexion de l'administrateur : avec --workers 2, « My account: admin » absent à la connexion ; vertes en série, rattrapage F)
// F-CONTENU-027 : preuve d'écran (Playwright), contre la pile. Recherche Docker par nom d'image, après un docker push (manifeste Docker V2 Schema 2).
// D-023 : le contenu est déposé par le protocole du format (comme le client officiel), pas par l'écran Upload ; CONTENU le
// trouve. La ligne du dépôt d'essai est la seule attendue (des restes d'autres preuves ne gênent pas).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';
import { envoyerHelm, envoyerPypi, hosted, publierNpm, pousserDocker } from '../aide-formats';

test('Recherche Docker', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await hosted(ctx, unique('preuve-docker'), 'docker');
  const image = `example/${unique('preuve-img')}`;
  await pousserDocker(ctx, nom, image, '1.0');
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Docker', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/docker$/);
  await page.getByLabel('Image name', { exact: true }).fill(image);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/search\/docker\?/);
  await expect(page.locator('tbody tr', { hasText: nom })).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
