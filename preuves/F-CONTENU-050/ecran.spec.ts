// F-CONTENU-050 (même parcours que F-CONTENU-052) : preuve d'écran (Playwright), contre la pile. Envoi raw par le formulaire : fichier, dossier ;
// « Upload complete. », la recherche sur ce qui a été envoyé, et le fichier est servi sur /repository/ (un seul contenu).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Envoi raw par l’écran', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-env')));
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/upload/${nom}`);
  await expect(titre(page)).toHaveText(`Upload to ${nom}`);
  await page.locator('input[type="file"]').setInputFiles({ name: 'guide.txt', mimeType: 'text/plain', buffer: Buffer.from('Bonjour') });
  await expect(page.getByLabel('File name')).toHaveValue('guide.txt');
  await page.getByLabel('Folder').fill('docs/v1');
  await page.getByRole('button', { name: 'Upload', exact: true }).click();
  await expect(avis(page)).toContainText('Upload complete.');
  await expect(page).toHaveURL(/\/search\?q=%22docs%2Fv1%2Fguide\.txt%22$/);
  const r = await ctx.get(`/repository/${nom}/docs/v1/guide.txt`, { headers: basic() });
  expect(r.status()).toBe(200);
  expect(await r.text()).toBe('Bonjour');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
