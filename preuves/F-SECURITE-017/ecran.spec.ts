// F-SECURITE-017 : preuve d'écran (Playwright), contre la pile. Privilege details : type, permission et propriétés du privilège.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Privilege details : type, permission et propriétés du privilège', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/privileges/demo-deploy');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('demo-deploy');
  await expect(page.getByRole('main')).toContainText('deploy:read');
});
