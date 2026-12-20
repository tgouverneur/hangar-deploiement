// F-DEPOTS-010 : preuve d'écran (Playwright), contre la pile. « Clear caches » d'un proxy : message, et l'audit l'inscrit.
import { api, connecter, expect, test } from '../aide-ecrans';
import { avis } from '../aide-depots';

test('Clear caches : demo-proxy', async ({ page }) => {
  await connecter(page, undefined, undefined, '/admin/repositories/demo-proxy');
  await page.getByRole('button', { name: 'Clear caches' }).click();
  await expect(avis(page)).toContainText('Caches of demo-proxy cleared.');
  const ctx = await api();
  expect((await ctx.post('/api/v1/repositories/demo-raw/clear-caches', { headers: ctx.xsrf })).status()).toBe(400);
  await ctx.dispose();
});
