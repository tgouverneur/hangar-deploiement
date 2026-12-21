// F-CONTENU-024 : preuve d'écran (Playwright), contre la pile. Écran de recherche Maven : par artifactId ; l'adresse garde le
// critère ; le composant envoyé pour la preuve est le seul résultat.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Recherche Maven', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-mvn')));
  const a = unique('preuve-art');
  await envoiMaven(ctx, nom, 'com.example', a, '1.0');
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Maven', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/maven2$/);
  await page.getByLabel('Artifact ID').fill(a);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(new RegExp(`/search/maven2\\?maven\\.artifactId=${a}$`));
  await expect(page.locator('tbody tr')).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
