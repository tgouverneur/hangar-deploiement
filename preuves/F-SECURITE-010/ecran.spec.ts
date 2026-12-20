// F-SECURITE-010 : preuve d'écran (Playwright), contre la pile. Roles : liste des rôles ; rôle intégré en lecture seule.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Roles : liste des rôles ; rôle intégré en lecture seule', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/roles');
  for (const r of ['demo-dev', 'demo-ops', 'hangar-admin']) await expect(page.getByRole('cell', { name: r, exact: true }).or(page.getByRole('link', { name: r, exact: true })).first()).toBeVisible();
  await page.goto('/access/roles/hangar-admin');
  await expect(page.getByText('Built-in role: read only.')).toBeVisible();
  await expect(page.getByRole('button', { name: 'Save' })).toHaveCount(0);
});
