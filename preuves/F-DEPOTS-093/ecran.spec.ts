// F-DEPOTS-093 : preuve d'écran (Playwright), contre la pile. Supprimer une règle libre ; une règle utilisée par un dépôt
// (demo-bloque, par demo-proxy) est refusée par le serveur (409).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis } from '../aide-depots';

test('Supprimer une règle de routage', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-route');
  expect((await ctx.post('/api/v1/routing-rules', { headers: ctx.xsrf, data: { name: nom, description: 'Preuve', mode: 'BLOCK', matchers: ['^/x/.*'] } })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/routing-rules/${nom}`);
  await page.getByRole('button', { name: 'Delete', exact: true }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).click();
  await expect(avis(page)).toContainText(nom);
  expect((await ctx.get(`/api/v1/routing-rules/${nom}`)).status()).toBe(404);
  expect((await ctx.delete('/api/v1/routing-rules/demo-bloque', { headers: ctx.xsrf })).status()).toBe(409);
  await ctx.dispose();
});
