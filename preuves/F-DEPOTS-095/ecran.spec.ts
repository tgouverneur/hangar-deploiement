// F-DEPOTS-095 : preuve d'écran (Playwright), contre la pile. « Test all repositories » : un chemin interne est bloqué pour
// demo-proxy (règle demo-bloque), permis pour les autres ; la règle se lit depuis le résultat.
import { connecter, expect, test } from '../aide-ecrans';
import { champ } from '../aide-depots';

test('Routing preview : demo-proxy bloque /interne/', async ({ page }) => {
  await connecter(page, undefined, undefined, '/admin/routing-rules');
  await page.getByRole('link', { name: 'Test all repositories' }).click();
  await expect(page.getByText('Nothing to show yet.')).toBeVisible();
  await champ(page, 'path').fill('/interne/a.txt');
  await page.getByRole('button', { name: 'Test', exact: true }).click();
  const ligne = page.locator('tbody tr', { has: page.getByText('demo-proxy', { exact: true }) });
  await expect(ligne).toContainText('demo-bloque');
  await ligne.click();
  await expect(page.getByRole('heading', { name: 'What rule demo-bloque says' })).toBeVisible();
});
