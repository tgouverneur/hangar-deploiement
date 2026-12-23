// F-AIDE-011 (RG-AIDE-014 ; R-A-06) : preuve d'écran (Playwright), contre la pile. Recherche dans la documentation, sans
// le serveur : « docker push » met clients/docker en tête, extrait en évidence, 20 résultats au plus ; une lettre : rien
// cherché ; « zzzz » : « No page matches “zzzz”. » ; aucune requête à l'API pendant la recherche, aucune hors de la pile.
// Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { horsLigne } from '../aide-documentation';

test('recherche hors ligne : docker push, une lettre, aucun résultat', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await page.goto('/help');
  const recherche = page.getByRole('searchbox', { name: 'Search the docs' });
  await expect(recherche).toBeVisible();
  const api: string[] = [];
  page.on('request', (r) => r.url().includes('/api/') && !/\/api\/v1\/(session|ui\/state)/.test(r.url()) && api.push(r.url()));
  await recherche.fill('docker push');
  const resultats = page.locator('.help-results li');
  await expect(resultats.first().locator('.help-results__title')).toContainText('Docker');
  expect(await resultats.count()).toBeLessThanOrEqual(20);
  await expect(resultats.first().locator('mark').first()).toBeVisible();
  await recherche.fill('d');
  await expect(resultats).toHaveCount(0);
  await recherche.fill('zzzz');
  await expect(page.getByText('No page matches “zzzz”.')).toBeVisible();
  await recherche.fill('docker push');
  await resultats.first().locator('.help-results__title').click();
  await expect(page).toHaveURL(/\/help\/clients\/docker/);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Docker');
  expect(api).toEqual([]);
  expect(dehors).toEqual([]);
});
