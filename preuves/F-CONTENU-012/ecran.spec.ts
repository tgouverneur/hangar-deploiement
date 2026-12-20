// F-CONTENU-012 (même parcours que F-CONTENU-003) : preuve d'écran (Playwright), contre la pile. Détail d'un composant maven envoyé par l'API :
// résumé, fichiers, extrait de dépendance Maven ; F-CONTENU-004 : détail d'un fichier (sommes, jamais téléchargé).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Composant maven : résumé, fichiers, extrait, détail d’un fichier', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-comp')));
  await envoiMaven(ctx, nom, 'com.example', 'preuve-lib', '1.0');
  await connecter(page, undefined, undefined, '/search?q=preuve-lib');
  const lien = page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) }).getByRole('link', { name: 'preuve-lib' });
  await lien.click();
  await expect(page).toHaveURL(new RegExp(`/components/${nom}/`));
  await expect(page.getByText('Overview').first()).toBeVisible();
  await expect(page.locator('#main')).toContainText('<artifactId>preuve-lib</artifactId>');
  await page.getByRole('button', { name: '/com/example/preuve-lib/1.0/preuve-lib-1.0.jar', exact: true }).click();
  await expect(page.getByText('Never downloaded')).toBeVisible();
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
