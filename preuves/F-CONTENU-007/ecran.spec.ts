// F-CONTENU-007 : preuve d'écran (Playwright), contre la pile. Supprimer un composant depuis son détail : confirmation,
// message, et le composant n'est plus servi sur /repository/ (un seul contenu).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Supprimer un composant', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-supc')));
  await envoiMaven(ctx, nom, 'com.example', 'preuve-sup', '1.0');
  await vu(ctx, nom);
  expect((await ctx.get(`/repository/${nom}/com/example/preuve-sup/1.0/preuve-sup-1.0.jar`, { headers: basic() })).status()).toBe(200);
  await connecter(page, undefined, undefined, '/search?q=preuve-sup');
  await page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) }).getByRole('link', { name: 'preuve-sup' }).click();
  await page.getByRole('button', { name: 'Delete component' }).click();
  const confirmer = page.getByRole('alertdialog', { name: 'Delete this component?' });
  await expect(confirmer).toContainText('The component preuve-sup/1.0 and all its files will be deleted.');
  await confirmer.getByRole('button', { name: 'Delete component' }).click();
  await expect(avis(page)).toContainText('Component preuve-sup/1.0 deleted.');
  expect((await ctx.get(`/repository/${nom}/com/example/preuve-sup/1.0/preuve-sup-1.0.jar`, { headers: basic() })).status()).toBe(404);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
