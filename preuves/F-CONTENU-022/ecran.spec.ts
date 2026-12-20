// F-CONTENU-022 (même parcours que F-CONTENU-020) : preuve d'écran (Playwright), contre la pile. Recherche rapide de l'en-tête : un composant
// envoyé pour la preuve est trouvé par son nom ; le résultat mène à son détail.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Recherche par mot', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-rech')));
  const a = unique('preuve-mot');
  await envoiMaven(ctx, nom, 'com.example', a, '1.0');
  await connecter(page);
  await page.getByRole('searchbox', { name: 'Search components' }).fill(a);
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(new RegExp(`/search\\?q=${a}$`));
  await expect(titre(page)).toHaveText('Search');
  await expect(page.locator('tbody tr')).toHaveCount(1);
  await page.getByRole('link', { name: a }).click();
  await expect(page).toHaveURL(new RegExp(`/components/${nom}/`));
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
