// F-DEPOTS-072 : preuve d'écran (Playwright), contre la pile. Créer un sélecteur : essayé d'abord (« Try » montre les
// fichiers retenus du vrai contenu : demo-raw /docs/guide.txt), puis créé ; une expression invalide est refusée.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, champ, liste, supprimer } from '../aide-depots';

test('Nouveau sélecteur : essai sur le contenu réel, puis création', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-sel');
  await connecter(page, undefined, undefined, '/admin/content-selectors/new');
  await page.getByRole('textbox', { name: 'Name' }).fill(nom);
  await page.getByLabel('Expression').fill('format == "raw" and path =^ "/docs/"');
  await liste(page, 'repository').selectOption('*');
  await page.getByRole('button', { name: 'Try', exact: true }).click();
  await expect(page.getByText('demo-raw: /docs/guide.txt')).toBeVisible();
  await page.getByRole('button', { name: 'Create selector' }).click();
  await expect(avis(page)).toContainText(`Content selector ${nom} created.`);
  expect((await (await ctx.get(`/api/v1/content-selectors/${nom}`)).json()).expression).toBe('format == "raw" and path =^ "/docs/"');
  const mauvais = await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf, data: { name: unique('preuve-sel'), expression: 'format ==' } });
  expect(mauvais.status()).toBe(400);
  void champ;
  await supprimer(ctx, `/api/v1/content-selectors/${nom}`);
  await ctx.dispose();
});
