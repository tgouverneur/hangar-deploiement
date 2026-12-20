// F-CONTENU-010 : preuve d'écran (Playwright), contre la pile. « Upload » depuis l'arbre d'un dépôt hosted mène à son envoi.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Upload depuis Browse', async ({ page }) => {
  await connecter(page, undefined, undefined, '/browse/demo-raw');
  const lien = page.locator('#main').getByRole('link', { name: 'Upload' });
  await expect(lien).toHaveAttribute('href', '/upload/demo-raw');
  await lien.click();
  await expect(titre(page)).toHaveText('Upload to demo-raw');
});
