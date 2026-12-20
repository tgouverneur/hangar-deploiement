// F-CONTENU-049 : preuve d'écran (Playwright), contre la pile. Upload : la liste des dépôts qui acceptent un envoi (hosted
// maven2, raw, apt) ; un groupe ou un proxy n'y est pas.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Upload : la liste', async ({ page }) => {
  await connecter(page);
  await menu(page).getByRole('link', { name: 'Upload', exact: true }).click();
  await expect(titre(page)).toHaveText('Upload');
  for (const n of ['demo-raw', 'demo-maven']) await expect(page.getByRole('link', { name: n, exact: true })).toBeVisible();
  for (const n of ['demo-maven-group', 'maven-central', 'demo-pypi']) await expect(page.getByRole('link', { name: n, exact: true })).toHaveCount(0);
});
