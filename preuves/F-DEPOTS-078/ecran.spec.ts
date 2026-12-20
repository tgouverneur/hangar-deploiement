// F-DEPOTS-078 : preuve d'écran (Playwright), contre la pile. Liste des politiques de nettoyage : demo-90-jours (raw) de la
// démonstration, avec son format ; une politique créée par l'API y apparaît.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { supprimer, titre } from '../aide-depots';

test('Cleanup policies : la liste', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-net');
  expect((await ctx.post('/api/v1/cleanup-policies', { headers: ctx.xsrf, data: { name: nom, format: 'maven2',
    criteria: { publishedMoreThanDays: 30 } } })).status()).toBe(201);
  await connecter(page, undefined, undefined, '/admin/cleanup-policies');
  await expect(titre(page)).toHaveText('Cleanup policies');
  await expect(page.getByRole('link', { name: 'demo-90-jours', exact: true })).toBeVisible();
  await expect(page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) })).toContainText('maven2');
  await supprimer(ctx, `/api/v1/cleanup-policies/${nom}`);
  await ctx.dispose();
});
