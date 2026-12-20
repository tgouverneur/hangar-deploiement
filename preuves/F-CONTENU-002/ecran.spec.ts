// F-CONTENU-002 : preuve d'écran (Playwright), contre la pile. Arbre d'un dépôt : dossiers, puis fichiers ; un fichier déposé
// par un client sur /repository/ y apparaît comme un fichier envoyé par l'écran (un seul contenu, vérification de la vague 3).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Arbre : dossier ouvert, fichiers des deux chemins d’envoi', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-arbre')));
  await vu(ctx, nom);
  await envoiRaw(ctx, nom, 'docs', 'ecran.txt', 'par l’écran');
  expect((await ctx.put(`/repository/${nom}/docs/client.txt`, { headers: basic(), data: 'par un client' })).status()).toBe(201);
  await connecter(page, undefined, undefined, `/browse/${nom}`);
  await page.getByRole('treeitem', { name: 'docs' }).locator('.hds-tree__row').click();
  await expect(page).toHaveURL(new RegExp(`/browse/${nom}\\?path=docs$`));
  await page.keyboard.press('ArrowRight');
  await expect(page.getByRole('treeitem', { name: 'ecran.txt' })).toBeVisible();
  await expect(page.getByRole('treeitem', { name: 'client.txt' })).toBeVisible();
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
