// F-CONTENU-025 : preuve d'écran (Playwright), contre la pile. Recherche Apt par nom de paquet, au clavier.
// D-023 : le paquet est déposé par l'API d'envoi de CONTENU (celle de l'écran Upload), puis l'écran Apt le trouve.
// Le dépôt apt demande une clé de signature : la preuve reprend, sans la recopier, la définition du dépôt de la preuve
// F-CONTENU-053 (clé d'essai ed25519 des preuves apt de FORMATS) et son paquet dpkg-deb -Zzstd.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, supprimer, vu } from '../aide-depots';

test('Recherche Apt', async ({ page }) => {
  test.setTimeout(90_000);
  const ici = dirname(test.info().file);
  const voisin = join(ici, '..', 'F-CONTENU-053');
  const ligne = readFileSync(join(voisin, 'envoi.hurl'), 'utf8').split('\n').find((l) => l.includes('"format": "apt"'));
  expect(ligne, 'définition du dépôt apt de F-CONTENU-053').toBeTruthy();
  const nom = unique('preuve-apt');
  const corps = JSON.parse(ligne!.replace('preuve-{{newUuid}}', nom));
  const ctx = await api();
  await depot(ctx, corps);
  await vu(ctx, nom);
  const deb = readFileSync(join(voisin, 'preuve-zst_1.0_amd64.deb'));
  const r = await ctx.post(`/api/v1/components?repository=${nom}`, { headers: ctx.xsrf, multipart: {
    'apt.asset1': { name: 'preuve-zst_1.0_amd64.deb', mimeType: 'application/vnd.debian.binary-package', buffer: deb } } });
  expect(r.status(), await r.text()).toBe(201);
  await connecter(page, undefined, undefined, '/search');
  await page.getByRole('navigation', { name: 'Kinds of search' }).getByRole('link', { name: 'Apt', exact: true }).click();
  await expect(page).toHaveURL(/\/search\/apt$/);
  await page.getByLabel('Name', { exact: true }).fill('preuve-zst');
  await page.keyboard.press('Enter');
  await expect(page).toHaveURL(/\/search\/apt\?/);
  const ligneDepot = page.locator('tbody tr', { hasText: nom });
  await expect(ligneDepot).toHaveCount(1);
  await expect(ligneDepot).toContainText('preuve-zst');
  await expect(ligneDepot).toContainText('1.0');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
