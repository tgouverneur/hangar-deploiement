// F-DEPOTS-080 : preuve d'écran (Playwright), contre la pile. Modifier une politique : nouveau critère, enregistré, relu.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';

test('Modifier une politique de nettoyage', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-net');
  expect((await ctx.post('/api/v1/cleanup-policies', { headers: ctx.xsrf, data: { name: nom, format: 'raw',
    criteria: { publishedMoreThanDays: 30 } } })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/cleanup-policies/${nom}`);
  await page.getByLabel('Published more than (days) ago').fill('45');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/cleanup-policies$/);
  expect((await (await ctx.get(`/api/v1/cleanup-policies/${nom}`)).json()).criteria.publishedMoreThanDays).toBe(45);
  await supprimer(ctx, `/api/v1/cleanup-policies/${nom}`);
  await ctx.dispose();
});
