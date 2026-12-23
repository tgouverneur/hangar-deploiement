import { Page, expect } from '@playwright/test';

/**
 * Aides des preuves de la documentation embarquée (AIDE, X-015, D-033). `horsLigne` bloque, dans ce navigateur, toute
 * adresse hors de la pile et les note : une preuve vérifie à la fin que la liste est vide (consultable hors ligne,
 * RG-AIDE-004, RG-AIDE-010, R-A-01). Le reste : les repères des écrans de l'aide.
 */
export async function horsLigne(page: Page): Promise<string[]> {
  const dehors: string[] = [];
  const pile = new URL(process.env['BASE_URL'] ?? 'http://127.0.0.1').origin;
  await page.route(
    (url) => url.origin !== pile && !url.protocol.startsWith('data') && !url.protocol.startsWith('blob'),
    (route) => {
      dehors.push(route.request().url());
      return route.abort();
    },
  );
  return dehors;
}

export const titre = (page: Page) => page.getByRole('heading', { level: 1 });
export const menu = (page: Page) => page.getByRole('navigation', { name: 'Main' });
export const sommaire = (page: Page) => page.getByRole('navigation', { name: 'Contents of the documentation' });
export const panneau = (page: Page) => page.locator('aside.hds-drawer');
export const article = (page: Page) => page.locator('.help-article');

/** Ouvre une page de la documentation et attend son titre. */
export async function ouvrirPage(page: Page, id: string, titrePage: string | RegExp) {
  await page.goto(`/help/${id}`);
  await expect(titre(page)).toHaveText(titrePage);
}

/** Chaque image de l'article est chargée et a un texte de remplacement. */
export async function imagesChargees(page: Page) {
  const images = article(page).locator('img');
  const n = await images.count();
  for (let i = 0; i < n; i++) {
    const img = images.nth(i);
    await img.scrollIntoViewIfNeeded();
    await expect.poll(() => img.evaluate((e: HTMLImageElement) => e.complete && e.naturalWidth > 0), { timeout: 10_000 }).toBe(true);
    expect((await img.getAttribute('alt'))?.trim().length ?? 0).toBeGreaterThan(0);
  }
  return n;
}
