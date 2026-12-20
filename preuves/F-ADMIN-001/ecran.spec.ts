// F-ADMIN-001 : entrée « Support » (RG-ADMIN-001 ; Hangar : section Operations du menu, D-018) : l'administrateur trouve
// Status, Logs (Log files, Log levels) et Support (System information, Support ZIP), chacun ouvre son écran ; pas de
// « Support Request » (D-020). Un utilisateur sans ces droits (alice, demo-dev) ne voit aucune de ces entrées.
import { connecter, expect, test } from '../aide-ecrans';

const menu = (page: import('@playwright/test').Page) => page.getByRole('navigation', { name: 'Main' });
async function ouvrir(page: import('@playwright/test').Page, groupes: string[]) {
  for (const g of groupes) {
    const b = menu(page).getByRole('button', { name: g, exact: true });
    if ((await b.getAttribute('aria-expanded')) === 'false') await b.click();
  }
}

test('Menu Operations : entrées du support', async ({ page }) => {
  await connecter(page);
  await ouvrir(page, ['Logs', 'Support']);
  const ecrans: [string, RegExp, string][] = [['Status', /\/operations\/status/, 'Status'],
    ['Log files', /\/operations\/logs$/, 'Log files'], ['Log levels', /\/operations\/logging/, 'Log levels'],
    ['System information', /\/operations\/system-information/, 'System information'],
    ['Support ZIP', /\/operations\/support-zip/, 'Support ZIP']];
  for (const [lien, adresse, titre] of ecrans) {
    await ouvrir(page, ['Logs', 'Support']);
    await menu(page).getByRole('link', { name: lien, exact: true }).click();
    await expect(page).toHaveURL(adresse);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText(titre);
  }
  await expect(menu(page).getByRole('link', { name: /Support request/i })).toHaveCount(0);
});

test('Menu Operations : rien pour un utilisateur sans droit', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  for (const lien of ['Status', 'Log files', 'Log levels', 'System information', 'Support ZIP']) {
    await expect(menu(page).getByRole('link', { name: lien, exact: true })).toHaveCount(0);
  }
});
