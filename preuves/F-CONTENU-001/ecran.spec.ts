// F-CONTENU-001 : preuve d'écran (Playwright), contre la pile. Browse : la liste des dépôts parcourables (dont un dépôt
// créé pour la preuve), chacun mène à son arbre.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Browse : la liste des dépôts', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-par')));
  await connecter(page);
  await menu(page).getByRole('link', { name: 'Browse', exact: true }).click();
  await expect(titre(page)).toHaveText('Browse');
  for (const n of ['demo-docs', 'demo-helm']) await expect(page.getByRole('link', { name: n, exact: true })).toBeVisible();
  await page.getByLabel('Filter by name, kind or format').fill('preuve-par');
  await expect(page.getByRole('link', { name: 'demo-docs', exact: true })).toHaveCount(0);
  await expect(page.getByRole('link', { name: nom, exact: true })).toBeVisible();
  await page.getByRole('link', { name: nom, exact: true }).click();
  await expect(page).toHaveURL(new RegExp(`/browse/${nom}$`));
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
