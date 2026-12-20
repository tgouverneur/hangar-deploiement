// F-ADMIN-002 : entrée « System » (RG-ADMIN-002 ; Hangar : section Operations du menu, D-018) : l'administrateur trouve Nodes,
// Tasks et Server settings (Email server, HTTP and proxy, Capabilities, API), chacun ouvre son écran ; ni « Licensing »
// (D-004) ni « Upgrade » (D-010). Un utilisateur sans ces droits (alice, demo-dev) n'en voit aucune.
import { connecter, expect, test } from '../aide-ecrans';

const menu = (page: import('@playwright/test').Page) => page.getByRole('navigation', { name: 'Main' });
async function ouvrir(page: import('@playwright/test').Page) {
  const b = menu(page).getByRole('button', { name: 'Server settings', exact: true });
  if ((await b.getAttribute('aria-expanded')) === 'false') await b.click();
}

test('Menu Operations : outils du système', async ({ page }) => {
  await connecter(page);
  const ecrans: [string, RegExp, string][] = [['Nodes', /\/operations\/nodes/, 'Nodes'], ['Tasks', /\/operations\/tasks/, 'Scheduled tasks'],
    ['Email server', /\/settings\/email/, 'Email server'], ['Capabilities', /\/settings\/capabilities/, 'Capabilities'],
    ['HTTP and proxy', /\/settings\//, ''], ['API', /\/settings\/api/, '']];
  for (const [lien, adresse, titre] of ecrans) {
    await ouvrir(page);
    await menu(page).getByRole('link', { name: lien, exact: true }).click();
    await expect(page).toHaveURL(adresse);
    if (titre) await expect(page.getByRole('heading', { level: 1 })).toHaveText(titre);
    else await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  }
  await ouvrir(page);
  for (const absent of [/Licens/i, /Upgrade/i]) await expect(menu(page).getByRole('link', { name: absent })).toHaveCount(0);
});

test('Menu Operations : outils du système invisibles sans droit', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  for (const lien of ['Nodes', 'Email server', 'Capabilities', 'API']) {
    await expect(menu(page).getByRole('link', { name: lien, exact: true })).toHaveCount(0);
  }
});
