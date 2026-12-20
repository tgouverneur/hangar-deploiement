// F-DEPOTS-089 (même parcours que F-DEPOTS-081) : preuve d'écran (Playwright), contre la pile. Supprimer une politique appliquée à un dépôt : elle disparaît,
// et le dépôt ne la nomme plus (F-DEPOTS-089).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, depot, rawHosted, supprimer } from '../aide-depots';

test('Supprimer une politique de nettoyage appliquée', async ({ page }) => {
  const ctx = await api();
  const pol = unique('preuve-net');
  expect((await ctx.post('/api/v1/cleanup-policies', { headers: ctx.xsrf, data: { name: pol, format: 'raw',
    criteria: { publishedMoreThanDays: 30 } } })).status()).toBe(201);
  const nom = await depot(ctx, { ...rawHosted(unique('preuve-net-dep')), cleanup: { policyNames: [pol] } });
  await connecter(page, undefined, undefined, `/admin/cleanup-policies/${pol}`);
  await page.getByRole('button', { name: 'Delete', exact: true }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).click();
  await expect(avis(page)).toContainText(pol);
  expect((await ctx.get(`/api/v1/cleanup-policies/${pol}`)).status()).toBe(404);
  const lu = await (await ctx.get(`/api/v1/repositories/${nom}`)).json();
  expect(lu.cleanup?.policyNames ?? []).not.toContain(pol);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
