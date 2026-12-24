// F-AIDE-010 (RG-AIDE-012, RG-AIDE-015 ; R-A-03, R-A-05) : preuve d'écran (Playwright), contre la pile. Le bouton « Help for
// this page » de l'écran des stockages ouvre sa section dans le panneau latéral, l'écran reste ; « Open full page » mène à
// /help/storage/blob-stores#blob-stores. Un utilisateur sans droit d'administration (alice) qui ouvre cette adresse reçoit
// « You cannot open this page » : son bouton d'aide ouvre la section de ce refus (using/home-and-navigation#denied), jamais
// celle de l'écran refusé (RG-AIDE-015) ; il lit pourtant la page de documentation des stockages (RG-AIDE-015, confirmée par Q-AIDE-001).
// Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { horsLigne, panneau, titre } from '../aide-documentation';

test('« ? » de l\'écran des stockages : panneau sur sa section, puis page entière', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await page.goto('/admin/blob-stores');
  await expect(titre(page)).toHaveText('Storage');
  await page.getByRole('button', { name: 'Help for this page' }).click();
  const cote = panneau(page);
  await expect(cote.getByRole('heading', { level: 2 }).first()).toHaveText('Blob stores');
  await expect(cote.locator('#blob-stores')).toBeInViewport();
  await expect(titre(page)).toHaveText('Storage');
  await cote.getByRole('link', { name: 'Open full page' }).click();
  await expect(page).toHaveURL(/\/help\/storage\/blob-stores#blob-stores$/);
  await expect(titre(page)).toHaveText('Blob stores');
  expect(dehors).toEqual([]);
});

test('sans droit : l\'aide de la page refusée, pas celle de l\'écran ; la documentation reste lisible', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  await page.goto('/admin/blob-stores');
  await expect(titre(page)).toHaveText('You cannot open this page');
  await page.getByRole('button', { name: 'Help for this page' }).click();
  const cote = panneau(page);
  await expect(cote.locator('[id="denied"]')).toBeInViewport();
  await expect(cote.locator('[id="blob-stores"]')).toHaveCount(0);
  await cote.getByRole('button', { name: 'Close help' }).click();
  await page.goto('/help/storage/blob-stores');
  await expect(titre(page)).toHaveText('Blob stores');
});
