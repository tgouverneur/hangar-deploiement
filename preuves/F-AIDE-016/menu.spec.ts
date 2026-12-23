// F-AIDE-016 (RG-AIDE-013, RG-AIDE-001 ; R-A-07) : preuve d'écran (Playwright), contre la pile. Le menu Help porte
// « Documentation » (même onglet, /help) avant « About », pour un utilisateur sans aucun droit d'administration ; aucun
// lien du menu ne sort de Hangar. Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { menu, titre } from '../aide-documentation';

test('Help : Documentation puis About, dans Hangar, pour alice (demo-dev)', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  const aide = menu(page);
  const doc = aide.getByRole('link', { name: 'Documentation', exact: true });
  const about = aide.getByRole('link', { name: 'About', exact: true });
  await expect(doc).toBeVisible();
  await expect(about).toBeVisible();
  await expect(doc).toHaveAttribute('href', '/help');
  await expect(doc).not.toHaveAttribute('target', /.+/);
  // « Documentation » vient avant « About ».
  const liens = await aide.getByRole('link').evaluateAll((els) => els.map((e) => e.textContent?.trim()));
  expect(liens.indexOf('Documentation')).toBeGreaterThanOrEqual(0);
  expect(liens.indexOf('Documentation')).toBeLessThan(liens.indexOf('About'));
  // Aucun lien du menu vers une autre adresse.
  const hrefs = await aide.locator('a[href]').evaluateAll((els) => els.map((e) => e.getAttribute('href') ?? ''));
  expect(hrefs.filter((h) => /^[a-z]+:/i.test(h) || h.startsWith('//'))).toEqual([]);
  const pages = page.context().pages().length;
  await doc.click();
  await expect(page).toHaveURL(/\/help$/);
  await expect(titre(page)).toHaveText('Documentation');
  expect(page.context().pages().length).toBe(pages);
});
