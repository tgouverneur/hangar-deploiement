// F-AIDE-001 (RG-AIDE-004, -010, -013 ; R-A-01, R-A-02) : preuve d'écran (Playwright), contre la pile. Help > Documentation
// ouvre la documentation embarquée, sans quitter Hangar et sans aucune adresse hors de la pile : cinq pages de rubriques
// différentes avec leurs images, pied « Documentation for Hangar <version d'About> », thème sombre suivi ; une page
// inconnue le dit et ramène au sommaire. Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { article, horsLigne, imagesChargees, menu, sommaire, titre } from '../aide-documentation';

test('Help > Documentation : cinq rubriques, images, version, thème sombre, hors ligne', async ({ page, request }) => {
  const dehors = await horsLigne(page);
  const about = await (await request.get('/api/v1/ui/about')).json();
  const version = String(about.version).match(/^\d+\.\d+\.\d+/)![0];
  await connecter(page);
  await menu(page).getByRole('link', { name: 'Documentation' }).click();
  await expect(page).toHaveURL(/\/help$/);
  await expect(titre(page)).toHaveText('Documentation');
  await expect(page.getByText(`Documentation for Hangar ${version}`, { exact: true })).toBeVisible();
  for (const [rubrique, page_] of [
    ['Getting started', 'Ways to install Hangar'],
    ['Clients', 'Maven'],
    ['Storage', 'Blob stores'],
    ['Security', 'Users'],
    ['Support', 'Status'],
  ]) {
    await sommaire(page).getByRole('link', { name: page_, exact: true }).first().click();
    await expect(titre(page)).toHaveText(page_);
    await expect(page.locator('.help-viewer__eyebrow')).toHaveText(rubrique);
    await expect(article(page)).not.toBeEmpty();
  }
  // Status (Support) a ses captures : chargées depuis la pile, avec un texte.
  expect(await imagesChargees(page)).toBeGreaterThan(0);
  await page.getByRole('button', { name: 'Switch to dark theme' }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await expect(titre(page)).toHaveText('Status');
  await page.getByRole('button', { name: 'Switch to light theme' }).click();
  await expect(page.getByText(`Documentation for Hangar ${version}`, { exact: true })).toBeVisible();
  expect(dehors).toEqual([]);
});

test('une page inconnue le dit et ramène au sommaire', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await page.goto('/help/nope');
  await expect(page.getByText('This page is not in the documentation of this version.')).toBeVisible();
  await page.getByRole('link', { name: 'Documentation home' }).click();
  await expect(page).toHaveURL(/\/help$/);
  await expect(titre(page)).toHaveText('Documentation');
  expect(dehors).toEqual([]);
});
