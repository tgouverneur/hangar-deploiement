// F-CONTENU-053 : preuve d'écran (Playwright), contre la pile. Envoi apt par le formulaire Upload : un paquet dpkg-deb -Zzstd
// (control.tar.zst) choisi dans l'écran, « Upload complete. », puis le paquet est servi par le dépôt à
// pool/p/preuve-zst/preuve-zst_1.0_amd64.deb (RG-CONTENU-080, D-023). Écrite par la vérification CONTENU (rattrapage E) :
// envoi.hurl prouve l'API, celle-ci prouve l'écran. Dépôt et paquet repris de envoi.hurl (clé d'essai des preuves apt).
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, supprimer, titre, vu } from '../aide-depots';

test('Envoi apt par l’écran', async ({ page }) => {
  test.setTimeout(90_000);
  const ici = dirname(test.info().file);
  const ligne = readFileSync(join(ici, 'envoi.hurl'), 'utf8').split('\n').find((l) => l.includes('"format": "apt"'));
  expect(ligne, 'définition du dépôt apt de envoi.hurl').toBeTruthy();
  const nom = unique('preuve-apt-env');
  const corps = JSON.parse(ligne!.replace('preuve-{{newUuid}}', nom));
  const ctx = await api();
  await depot(ctx, corps);
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/upload/${nom}`);
  await expect(titre(page)).toHaveText(`Upload to ${nom}`);
  await page.locator('input[type="file"]').setInputFiles({ name: 'preuve-zst_1.0_amd64.deb',
    mimeType: 'application/vnd.debian.binary-package', buffer: readFileSync(join(ici, 'preuve-zst_1.0_amd64.deb')) });
  await page.getByRole('button', { name: 'Upload', exact: true }).click();
  await expect(avis(page)).toContainText('Upload complete.');
  await expect(page).toHaveURL(/\/search\?q=/);
  const r = await ctx.get(`/repository/${nom}/pool/p/preuve-zst/preuve-zst_1.0_amd64.deb`, { headers: basic() });
  expect(r.status()).toBe(200);
  expect((await r.body()).length).toBe(602);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
