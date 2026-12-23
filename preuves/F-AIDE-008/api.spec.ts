// F-AIDE-008 (RG-AIDE-009) : preuve d'écran (Playwright), contre la pile. Reference > Using the API : authentification,
// erreurs, listes, versions, et le renvoi à l'écran API de Hangar (Operations > Server settings > API, F-TRAITEMENTS-051),
// qui reste la référence de chaque opération ; cet écran s'ouvre et montre les opérations.
// Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { article, horsLigne, imagesChargees, ouvrirPage } from '../aide-documentation';

test('Using the API : sections attendues, renvoi à l\'écran API', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await ouvrirPage(page, 'reference/api', 'Using the API');
  for (const a of ['api', 'authentication', 'errors', 'lists', 'versions']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await expect(article(page)).toContainText('Operations > Server settings > API');
  await expect(article(page)).toContainText('X-XSRF-TOKEN');
  expect(await imagesChargees(page)).toBeGreaterThan(0);
  await page.goto('/settings/api');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('API');
  expect(dehors).toEqual([]);
});
