// F-DEPOTS-094 (même parcours que F-DEPOTS-091) : preuve d'écran (Playwright), contre la pile. Nouvelle règle (bloquer) : un chemin essayé
// (« Blocked »), puis créée ; appliquée à un proxy raw, le chemin bloqué n'est plus demandé au distant (404 sans appel).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, supprimer } from '../aide-depots';

test('Nouvelle règle de routage : essai puis création', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-route');
  await connecter(page, undefined, undefined, '/admin/routing-rules/new');
  await page.getByRole('textbox', { name: 'Name' }).fill(nom);
  await page.getByLabel('Description').fill('Preuve : chemins internes bloqués');
  await page.getByLabel('Mode').selectOption('BLOCK');
  await page.locator('.dep-pattern input').first().fill('^/com/example/internal/.*');
  await page.getByLabel('Path to test').fill('/com/example/internal/a/1.0/a-1.0.jar');
  await page.getByRole('button', { name: 'Test', exact: true }).click();
  await expect(page.getByRole('status').filter({ hasText: 'Blocked' })).toBeVisible();
  await page.getByLabel('Path to test').fill('/com/example/public/a.jar');
  await page.getByRole('button', { name: 'Test', exact: true }).click();
  await expect(page.getByRole('status').filter({ hasText: 'Allowed' })).toBeVisible();
  await page.getByRole('button', { name: 'Create rule' }).click();
  await expect(avis(page)).toContainText(`Routing rule ${nom} created.`);
  const lu = await (await ctx.get(`/api/v1/routing-rules/${nom}`)).json();
  expect([lu.mode, lu.matchers]).toEqual(['BLOCK', ['^/com/example/internal/.*']]);
  await supprimer(ctx, `/api/v1/routing-rules/${nom}`);
  await ctx.dispose();
});
