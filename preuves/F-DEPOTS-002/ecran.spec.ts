// F-DEPOTS-002 : preuve d'écran (Playwright), contre la pile. Liste des dépôts : nom, genre, format, stockage, état, adresse ;
// filtre par le serveur (paramètre q) ; un dépôt créé par l'API apparaît, et disparaît une fois supprimé.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, rawHosted, supprimer, titre } from '../aide-depots';

test('Repositories : la liste, le filtre, un dépôt ajouté puis retiré', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-liste')));
  await connecter(page, undefined, undefined, '/admin/repositories');
  await expect(titre(page)).toHaveText('Repositories');
  const ligne = page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) });
  await expect(page.getByRole('link', { name: 'demo-raw', exact: true })).toBeVisible();
  // La liste est paginée : le filtre (par le serveur) amène le dépôt de la preuve.
  const filtre = page.waitForRequest((r) => r.url().includes('/api/v1/repositories?') && r.url().includes('q=preuve-liste'));
  await page.getByLabel('Filter by name, format, kind or storage').fill('preuve-liste');
  await filtre;
  await expect(page.locator('tbody tr', { has: page.getByText('demo-raw', { exact: true }) })).toHaveCount(0);
  await expect(ligne.locator('td').nth(1)).toHaveText('Hosted');
  await expect(ligne.locator('td').nth(2)).toHaveText('raw');
  await expect(ligne.locator('td').nth(3)).toHaveText('default');
  await expect(ligne.locator('td').nth(5)).toContainText(`/repository/${nom}/`);
  await expect(ligne).toHaveCount(1);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await page.reload();
  await expect(page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) })).toHaveCount(0);
  await ctx.dispose();
});
