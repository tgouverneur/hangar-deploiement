// F-COQUILLE-043 : preuve d'écran (Playwright), contre la pile. Section d’administration : menu latéral groupé (Access), entrées selon les droits.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Section d’administration : menu latéral groupé (Access), entrées selon les droits', async ({ page }) => {
  await connecter(page);
  const nav = page.getByRole('navigation', { name: 'Main' });
  await expect(nav.getByRole('heading', { name: 'Access' })).toBeVisible();
  await nav.getByRole('button', { name: 'Sign-in' }).click();
  await expect(nav.getByRole('link', { name: 'Realms' })).toBeVisible();
  await nav.getByRole('link', { name: 'Realms' }).click();
  await expect(page).toHaveURL(/\/access\/realms$/);
});
