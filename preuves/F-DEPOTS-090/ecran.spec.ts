// F-DEPOTS-090 : preuve d'écran (Playwright), contre la pile. Liste des règles de routage : demo-bloque (démonstration),
// sa description et le nombre de dépôts qui l'utilisent.
import { connecter, expect, test } from '../aide-ecrans';
import { titre } from '../aide-depots';

test('Routing rules : la liste', async ({ page }) => {
  await connecter(page, undefined, undefined, '/admin/routing-rules');
  await expect(titre(page)).toHaveText('Routing rules');
  await expect(page.locator('tbody tr', { has: page.getByText('demo-bloque', { exact: true }) }).locator('td'))
    .toHaveText(['demo-bloque', 'Block internal paths', '1 repository']);
});
