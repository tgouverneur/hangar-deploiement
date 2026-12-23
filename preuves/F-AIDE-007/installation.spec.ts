// F-AIDE-007 (RG-AIDE-008, X-012, X-014, X-017) : preuve d'écran (Playwright), contre la pile. Install and upgrade : les
// pages Kubernetes, VM, assistant de setup (une section par étape, ancres lues par le bouton d'aide de l'assistant),
// mise à jour, désinstallation, dépannage ; System > Updates. L'aide de chaque étape ouverte depuis l'assistant d'une
// installation neuve : scénario exigences/X-014/setup-aide.py (même fonction). Vérification AIDE X-012 à X-017 (2026-12-23).
import { connecter, expect, test } from '../aide-ecrans';
import { article, horsLigne, ouvrirPage, sommaire } from '../aide-documentation';

test('Install and upgrade : six pages, une section par étape du setup, page Updates', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await ouvrirPage(page, 'install/kubernetes', 'Install on Kubernetes');
  for (const t of ['Install on Kubernetes', 'Install on a VM', 'Setup wizard', 'Upgrade Hangar', 'Uninstall Hangar', 'Troubleshooting']) {
    await expect(sommaire(page).getByRole('link', { name: t, exact: true })).toBeVisible();
  }
  for (const a of ['prerequisites', 'values', 'install', 'setup-token', 'check']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await ouvrirPage(page, 'install/vm', 'Install on a VM');
  for (const a of ['prerequisites', 'install', 'setup', 'check']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await ouvrirPage(page, 'install/setup-wizard', 'Setup wizard');
  for (const a of ['token', 'steps', 'public-address', 'https-certificate', 'encryption-key', 'formats', 'storage', 'default-repositories',
    'sign-in-sources', 'passwords-and-sessions', 'administrator-account', 'guest-access', 'email', 'updates', 'review', 'done']) {
    await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  }
  await expect(article(page)).toContainText('no account and no default password');
  await ouvrirPage(page, 'install/upgrade', 'Upgrade Hangar');
  for (const a of ['vm', 'rollback', 'backup', 'kubernetes']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await ouvrirPage(page, 'install/uninstall', 'Uninstall Hangar');
  for (const a of ['vm', 'kubernetes']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await ouvrirPage(page, 'install/troubleshooting', 'Troubleshooting');
  for (const a of ['vm-token', 'kubernetes']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  await ouvrirPage(page, 'system/updates', 'Updates');
  for (const a of ['updates', 'one-click-update', 'new-version-banner']) await expect(article(page).locator(`[id="${a}"]`)).toHaveCount(1);
  expect(dehors).toEqual([]);
});
