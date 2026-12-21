// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-052 : preuve d'écran (Playwright), contre la pile. User tokens : durée hors bornes refusée sous le champ ; changer
// la durée demande confirmation, puis « User token settings saved » ; relu par l'API. Remis à 90 jours (démonstration).
import { champ } from '../aide-depots';
import { api, connecter, expect, message, test } from '../aide-ecrans';

test('User tokens : réglages, confirmation de la nouvelle durée', async ({ page }) => {
  const ctx = await api();
  const base = { enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 };
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: base })).status()).toBe(200);
  await connecter(page, undefined, undefined, '/access/user-tokens');
  await expect(page.getByRole('heading', { level: 1, name: 'User tokens' })).toBeVisible();
  await expect(page.getByRole('switch', { name: 'User tokens on', exact: true })).toBeChecked();
  await expect(page.getByRole('switch', { name: 'Tokens expire', exact: true })).toBeChecked();
  const jours = champ(page, 'expirationDays');
  await expect(jours).toHaveValue('90');
  await jours.fill('1000');
  await page.getByRole('button', { name: 'Save' }).click();
  const d = page.getByRole('dialog', { name: 'Change the expiry of user tokens?' });
  if (await d.count()) await d.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-text-field[name="expirationDays"]')).toContainText(/999/);
  await jours.fill('45');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(d).toBeVisible();
  await expect(d).toContainText('The new duration applies to existing tokens');
  await d.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText('User token settings saved');
  expect((await (await ctx.get('/api/v1/security/user-tokens/settings')).json()).expirationDays).toBe(45);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: base })).status()).toBe(200);
  await ctx.dispose();
});
