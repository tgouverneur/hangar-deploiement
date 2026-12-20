// F-CONTENU-055 : preuve d'écran (Playwright), contre la pile. Écran Tags (lecture seule, Q-CONTENU-002) : une étiquette créée
// et posée par l'API (comme une chaîne d'intégration) est dans la liste (filtre par nom), son détail montre ses propriétés,
// et « Find components with this tag » mène à la recherche qui trouve le composant étiqueté. L'écran n'offre aucune création.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, envoiMaven, mavenHosted, supprimer } from '../aide-depots';

test('Tags : liste, détail, composants étiquetés', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-tags')));
  const a = unique('preuve-tags-art');
  await envoiMaven(ctx, nom, 'com.example', a, '1.0');
  const etiquette = unique('preuve-etiquette');
  expect((await ctx.post('/api/v1/tags', { headers: ctx.xsrf, data: { name: etiquette, attributes: { pipeline: 142 } } })).status()).toBe(201);
  const pose = await ctx.post(`/api/v1/tags/${etiquette}/components?repository=${nom}`, { headers: ctx.xsrf });
  expect((await pose.json()).changed).toBe(1);
  await connecter(page, undefined, undefined, '/tags');
  await expect(page.getByRole('heading', { level: 1, name: 'Tags' })).toBeVisible();
  await expect(page.locator('#main').getByRole('button', { name: /^(create|new|add)( tag)?$/i })).toHaveCount(0);
  await page.getByLabel('Filter by name').fill(etiquette);
  await page.getByRole('link', { name: etiquette, exact: true }).click();
  await expect(page.getByRole('heading', { level: 1, name: `Tag ${etiquette}` })).toBeVisible();
  await expect(page.locator('pre')).toContainText('142');
  await page.getByRole('link', { name: 'Find components with this tag' }).click();
  await expect(page).toHaveURL(new RegExp(`/search/advanced\\?tag=${etiquette}`));
  await expect(page.locator('tbody tr', { hasText: nom })).toHaveCount(1);
  await ctx.delete(`/api/v1/tags/${etiquette}`, { headers: ctx.xsrf });
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
