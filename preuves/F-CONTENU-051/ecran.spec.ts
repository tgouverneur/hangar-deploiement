// F-CONTENU-051 : preuve d'écran (Playwright), contre la pile. Envoi maven par le formulaire : coordonnées, POM généré ;
// ensuite le jar, le POM, maven-metadata.xml et la somme du POM sont servis sur /repository/ (RG-CONTENU-078).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Envoi maven par l’écran', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('preuve-envm')));
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/upload/${nom}`);
  await page.locator('input[type="file"]').setInputFiles({ name: 'preuve-ecran-1.0.jar', mimeType: 'application/java-archive', buffer: Buffer.from('PK\u0003\u0004jar') });
  await page.getByLabel('Group ID').fill('com.example');
  await page.getByLabel('Artifact ID').fill('preuve-ecran');
  await page.getByLabel('Version').fill('1.0');
  await page.getByLabel('Also create a POM from these coordinates').check();
  await page.getByLabel('Extension').first().fill('jar');
  await page.getByRole('button', { name: 'Upload', exact: true }).click();
  await expect(avis(page)).toContainText('Upload complete.');
  const base = `/repository/${nom}/com/example/preuve-ecran`;
  expect((await ctx.get(`${base}/1.0/preuve-ecran-1.0.jar`, { headers: basic() })).status()).toBe(200);
  expect(await (await ctx.get(`${base}/1.0/preuve-ecran-1.0.pom`, { headers: basic() })).text()).toContain('<artifactId>preuve-ecran</artifactId>');
  expect(await (await ctx.get(`${base}/maven-metadata.xml`, { headers: basic() })).text()).toContain('<version>1.0</version>');
  expect((await ctx.get(`${base}/1.0/preuve-ecran-1.0.pom.sha1`, { headers: basic() })).status()).toBe(200);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
