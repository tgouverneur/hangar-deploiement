// F-COQUILLE-005 : preuve d'écran (Playwright), contre la pile. Se déconnecter : message, bouton « Sign in » revenu, session fermée côté serveur.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Se déconnecter : message, bouton « Sign in » revenu, session fermée côté serveur', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026', '/account');
  await page.getByRole('button', { name: 'Sign out' }).click();
  await expect(page.getByRole('banner').getByRole('link', { name: 'Sign in' })).toBeVisible();
  await expect(page.locator('hds-alert[role=status]')).toContainText('You are signed out.');
  const r = await page.request.get('/api/v1/session');
  expect((await r.json()).authenticated).toBe(false);
});
