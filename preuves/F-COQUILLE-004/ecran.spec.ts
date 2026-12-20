// F-COQUILLE-004 : preuve d'écran (Playwright), contre la pile. Se connecter à l’écran : message « Signed in as … », compte dans l’en-tête.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Se connecter à l’écran : message « Signed in as … », compte dans l’en-tête', async ({ page }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(message(page)).toContainText('Signed in as alice.');
});
