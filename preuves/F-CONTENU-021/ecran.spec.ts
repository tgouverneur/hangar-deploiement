// F-CONTENU-021 : preuve d'écran (Playwright), contre la pile. Recherche avancée par critères : un critère ajouté (« Add
// criterion »), l'adresse le garde ; le composant envoyé pour la preuve est trouvé.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Recherche par critères', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-crit')));
  const a = unique('preuve-crit-art');
  await envoiMaven(ctx, nom, 'com.example', a, '1.0');
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Advanced', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/advanced/);
  await page.getByRole('combobox').filter({ hasText: 'Choose a criterion' }).selectOption({ label: 'Maven: Artifact ID' });
  await page.getByRole('textbox', { name: 'Artifact ID' }).fill(a);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(new RegExp(`maven\\.artifactId=${a}`));
  await expect(page.locator('tbody tr')).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
