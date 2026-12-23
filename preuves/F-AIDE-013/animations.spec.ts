// F-AIDE-013 (RG-AIDE-018 ; R-A-14) : preuve d'écran (Playwright), contre la pile. Les animations SVG et CSS de la
// documentation embarquée : chacune a un nom accessible (ce qu'elle montre) ; elle bouge ; avec prefers-reduced-motion,
// plus rien ne bouge (image fixe). Aucune ressource hors de la pile. Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { article, horsLigne, ouvrirPage } from '../aide-documentation';

const PAGES: [string, string][] = [
  ['install/upgrade', 'Upgrade Hangar'],
  ['install/kubernetes', 'Install on Kubernetes'],
];

async function enMouvement(page: import('@playwright/test').Page) {
  return article(page).locator('figure.help-animation svg').first().evaluate((svg) =>
    svg.getAnimations({ subtree: true }).filter((a) => a.playState === 'running').length);
}

test('animations : nom accessible, mouvement, image fixe avec prefers-reduced-motion', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  for (const [id, titrePage] of PAGES) {
    await page.emulateMedia({ reducedMotion: 'no-preference' });
    await ouvrirPage(page, id, titrePage);
    const figures = article(page).locator('figure.help-animation');
    expect(await figures.count()).toBeGreaterThan(0);
    const svg = figures.first().locator('svg').first();
    await svg.scrollIntoViewIfNeeded();
    expect((await svg.getAttribute('aria-label'))?.length ?? 0).toBeGreaterThan(20);
    await expect.poll(() => enMouvement(page)).toBeGreaterThan(0);
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await ouvrirPage(page, id, titrePage);
    await expect.poll(() => enMouvement(page)).toBe(0);
  }
  expect(dehors).toEqual([]);
});
