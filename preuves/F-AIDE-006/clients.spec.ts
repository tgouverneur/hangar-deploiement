// F-AIDE-006 (RG-AIDE-007 ; R-A-17) : preuve d'écran (Playwright), contre la pile. Help > Documentation > Clients : une page
// par format (Maven, APT, Raw, Docker, npm, PyPI, Helm) avec ses sections (envoi, lecture, proxy ou group), des blocs de
// commandes avec « Copy », les adresses de la plage fictive (hangar.example.org) et le refus d'envoi vers un group (D-011).
// Les commandes elles-mêmes, suivies à la lettre sur la pile : voir livraison.md du module (R-A-17).
// Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { article, horsLigne, ouvrirPage, sommaire } from '../aide-documentation';

const PAGES: [string, string, string[]][] = [
  ['clients/maven', 'Maven', ['read', 'deploy', 'proxy']],
  ['clients/apt', 'APT', ['hosted', 'upload', 'install', 'proxy']],
  ['clients/raw', 'Raw', ['upload', 'download', 'proxy-group']],
  ['clients/docker', 'Docker', ['login', 'push', 'pull', 'proxy', 'group']],
  ['clients/npm', 'npm', ['install', 'login', 'publish', 'proxy']],
  ['clients/pypi', 'PyPI', ['install', 'upload', 'proxy', 'group']],
  ['clients/helm', 'Helm', ['upload', 'install', 'proxy', 'group']],
];

test('une page par format, avec ses sections et ses commandes copiables', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await ouvrirPage(page, 'clients/index', 'Connect your tools');
  for (const [, titrePage] of PAGES) {
    await expect(sommaire(page).getByRole('link', { name: titrePage, exact: true }).first()).toBeVisible();
  }
  for (const [id, titrePage, ancres] of PAGES) {
    await ouvrirPage(page, id, titrePage);
    for (const a of ancres) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
    const blocs = article(page).locator('pre');
    expect(await blocs.count()).toBeGreaterThan(1);
    await expect(article(page).getByRole('button', { name: /^Copy/ }).first()).toBeVisible();
    await expect(article(page)).toContainText('hangar.example.org');
  }
  // Un group ne reçoit pas d'envoi : la page Docker le dit.
  await ouvrirPage(page, 'clients/docker', 'Docker');
  await expect(article(page).locator('[id="group"]')).toBeVisible();
  expect(dehors).toEqual([]);
});
