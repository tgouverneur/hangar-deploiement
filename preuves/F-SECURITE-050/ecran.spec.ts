// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-050 : preuve d'écran (Playwright), contre la pile. Anonymous access : l’accès invité est coupé puis rétabli à l’écran ; l’état le suit.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Anonymous access : l’accès invité est coupé puis rétabli à l’écran ; l’état le suit', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/anonymous');
  const bascule = page.getByRole('switch', { name: 'Let visitors use Hangar without signing in' });
  await expect(bascule).toBeChecked();
  await bascule.click();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText('Guest access settings saved');
  const ctx = await api();
  expect((await (await ctx.get('/api/v1/security/anonymous')).json()).enabled).toBe(false);
  await page.getByRole('switch', { name: 'Let visitors use Hangar without signing in' }).click();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText('Guest access settings saved');
  expect((await (await ctx.get('/api/v1/security/anonymous')).json()).enabled).toBe(true);
});
