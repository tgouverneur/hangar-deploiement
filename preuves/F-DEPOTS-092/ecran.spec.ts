// F-DEPOTS-092 : preuve d'écran (Playwright), contre la pile. Modifier une règle : passer en « Allow », enregistrée, relue.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer } from '../aide-depots';

test('Modifier une règle de routage', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-route');
  expect((await ctx.post('/api/v1/routing-rules', { headers: ctx.xsrf, data: { name: nom, description: 'Preuve', mode: 'BLOCK', matchers: ['^/x/.*'] } })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/admin/routing-rules/${nom}`);
  await page.getByLabel('Mode').selectOption('ALLOW');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/routing-rules$/);
  expect((await (await ctx.get(`/api/v1/routing-rules/${nom}`)).json()).mode).toBe('ALLOW');
  await supprimer(ctx, `/api/v1/routing-rules/${nom}`);
  await ctx.dispose();
});
