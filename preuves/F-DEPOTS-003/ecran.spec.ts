// F-DEPOTS-003 : preuve d'écran (Playwright), contre la pile. État de chaque dépôt dans la liste : en ligne, hors ligne
// (changé par l'API, relu par l'écran) ; un proxy montre l'état de son distant.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, rawHosted, supprimer } from '../aide-depots';

test('Repositories : état en service puis hors service ; état du distant d’un proxy', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-etat')));
  await connecter(page, undefined, undefined, '/admin/repositories');
  const ligne = () => page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) });
  const filtrer = async () => page.getByLabel('Filter by name, format, kind or storage').fill(nom);
  await filtrer();
  await expect(ligne().locator('td').nth(4)).toContainText('Serving');
  const corps = { ...rawHosted(nom), online: false };
  expect((await ctx.put(`/api/v1/repositories/${nom}`, { headers: ctx.xsrf, data: corps })).status()).toBe(200);
  const st = await (await ctx.get('/api/v1/repository-statuses')).json();
  expect(st.items.find((s: { name: string }) => s.name === nom).online).toBe(false);
  await page.reload();
  await filtrer();
  await expect(ligne().locator('td').nth(4)).toContainText('Not serving');
  await page.getByLabel('Filter by name, format, kind or storage').fill('demo-proxy');
  const proxy = page.locator('tbody tr', { has: page.getByText('demo-proxy', { exact: true }) });
  await expect(proxy.locator('td').nth(4)).toContainText('Remote');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
