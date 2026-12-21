// F-CONTENU-026 : preuve d'écran (Playwright), contre la pile. Écran de recherche Raw : par nom de fichier.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Recherche Raw', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-rraw')));
  const f = `${unique('preuve-fichier')}.txt`;
  await envoiRaw(ctx, nom, 'docs', f, 'x');
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Raw', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/raw$/);
  await page.getByRole('textbox').first().fill(`docs/${f}`);
  await page.keyboard.press('Enter');
  await expect(page.locator('tbody tr')).toHaveCount(1);
  await expect(page.locator('tbody tr')).toContainText(nom);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
