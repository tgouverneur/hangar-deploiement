// F-COQUILLE-045 : en-tête de l'application (RG-COQUILLE-058 à RG-COQUILLE-068) : logo « Hangar » qui ramène à l'accueil,
// recherche rapide, « System health », « Reload data » (« Data reloaded »), aide (vers About), compte, thème (sombre gardé
// au rechargement, C34). Pas d'en-tête sur « Sign in ».
import { connecter, expect, test } from '../aide-ecrans';

test('En-tête : logo, recherche, état, rechargement, aide, compte, thème', async ({ page }) => {
  await connecter(page);
  const tete = page.getByRole('banner');
  await expect(tete.getByRole('searchbox')).toBeVisible();
  await expect(tete.getByRole('link', { name: 'Health: all checks pass' }).or(tete.getByRole('link', { name: 'Health: attention needed' }))).toBeVisible();
  await tete.getByRole('button', { name: 'Reload data' }).click();
  await expect(page.locator('hds-alert').filter({ hasText: 'Data reloaded' }).first()).toBeVisible();
  await tete.getByRole('link', { name: 'Help: about Hangar' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('About Hangar');
  await tete.getByRole('link', { name: /Hangar/ }).first().click();
  await expect(page.getByRole('heading', { name: 'Welcome to Hangar' })).toBeVisible();
  await expect(tete.getByRole('link', { name: /^My account: / })).toBeVisible();
  const theme = tete.getByRole('button', { name: /^Switch to (dark|light) theme$/ });
  if ((await theme.getAttribute('aria-label')) === 'Switch to light theme') await theme.click();
  await tete.getByRole('button', { name: 'Switch to dark theme' }).click();
  await expect(tete.getByRole('button', { name: 'Switch to light theme' })).toBeVisible();
  await page.reload();
  await expect(page.getByRole('banner').getByRole('button', { name: 'Switch to light theme' })).toBeVisible();
  await page.getByRole('banner').getByRole('button', { name: 'Switch to light theme' }).click();
});
