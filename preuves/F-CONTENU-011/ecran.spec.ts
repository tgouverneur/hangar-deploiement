// F-CONTENU-011 : preuve d'écran (Playwright), contre la pile. Instantanés d'un composant maven : deux versions horodatées
// d'une même 1.0-SNAPSHOT déposées par un client (comme mvn deploy) ; l'arbre les range sous la version de base.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Instantanés maven dans Browse', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-snap'), 'SNAPSHOT'));
  await vu(ctx, nom);
  const base = `/repository/${nom}/com/example/preuve-snap/1.0-SNAPSHOT/preuve-snap-1.0-`;
  for (const h of ['20261219.101530-1', '20261219.101531-2']) {
    const pom = `<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve-snap</artifactId><version>1.0-SNAPSHOT</version></project>`;
    expect((await ctx.put(`${base}${h}.pom`, { headers: { ...basic(), 'Content-Type': 'application/xml' }, data: pom })).status()).toBe(201);
  }
  await connecter(page, undefined, undefined, `/browse/${nom}?path=com/example/preuve-snap/1.0-SNAPSHOT`);
  const dossier = page.getByRole('treeitem', { name: '1.0-SNAPSHOT' });
  await expect(dossier).toBeVisible();
  await dossier.focus();
  await page.keyboard.press('ArrowRight');
  await expect(page.getByRole('treeitem', { name: /1\.0-20261219\.101530-1/ })).toBeVisible();
  await expect(page.getByRole('treeitem', { name: /1\.0-20261219\.101531-2/ })).toBeVisible();
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
