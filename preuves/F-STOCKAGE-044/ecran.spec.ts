// F-STOCKAGE-044 : preuve d'écran (Playwright), contre la pile. « Data store » : la connexion PostgreSQL, en lecture seule.
import { connecter, expect, test } from '../aide-ecrans';

test('Data store : connexion à la base, sans champ modifiable', async ({ page }) => {
  await connecter(page);
  await page.goto('/admin/data-store');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Database');
  await expect(page.getByText('jdbc:postgresql://postgres:5432/hangar')).toBeVisible();
  await expect(page.locator('main input, main select, main textarea')).toHaveCount(0);
});
