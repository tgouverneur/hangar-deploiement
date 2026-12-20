// F-DEPOTS-071 : preuve d'écran (Playwright), contre la pile. Liste des sélecteurs de contenu : ceux de la démonstration
// (demo-docs, docs-raw), avec leur expression ; un sélecteur créé par l'API y apparaît.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer, titre } from '../aide-depots';

test('Content selectors : la liste', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-sel');
  expect((await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf,
    data: { name: nom, description: 'Preuve', expression: 'format == "raw"' } })).status()).toBe(201);
  await connecter(page, undefined, undefined, '/admin/content-selectors');
  await expect(titre(page)).toHaveText('Content selectors');
  for (const n of ['demo-docs', 'docs-raw', nom]) await expect(page.getByRole('link', { name: n, exact: true })).toBeVisible();
  await expect(page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) })).toContainText('Preuve');
  await supprimer(ctx, `/api/v1/content-selectors/${nom}`);
  await ctx.dispose();
});
