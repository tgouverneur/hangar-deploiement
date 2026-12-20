// F-DEPOTS-033 : preuve d'écran (Playwright), contre la pile. Formulaire d'un dépôt apt proxy : création par l'écran,
// relu par l'API, rouvert à l'écran (vue et modification), puis supprimé par l'API.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, champ, liste, supprimer, titre } from '../aide-depots';

test('Dépôt apt proxy : créé par son formulaire, relu, rouvert', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = unique('preuve-apt-proxy');
  await connecter(page, undefined, undefined, '/admin/repositories/new');
  await expect(titre(page)).toHaveText('Choose a format and kind');
  await page.getByRole('link', { name: /^apt \(proxy\)/ }).click();
  await expect(titre(page)).toHaveText('New apt proxy repository');
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await liste(page, 'storageName').selectOption('default');
  await page.getByLabel('Remote address').fill('http://deb.debian.org/debian/');
  await champ(page, 'distribution').fill('bookworm');
  await page.getByRole('button', { name: 'Create', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/repositories$/);
  await expect(avis(page)).toContainText(`Repository ${nom} created.`);
  const r = await ctx.get(`/api/v1/repositories/${nom}`);
  expect(r.status()).toBe(200);
  const lu = await r.json();
  expect([lu.format, lu.kind, lu.online, lu.storage.name]).toEqual(['apt', 'proxy', true, 'default']);
  await page.goto(`/admin/repositories/${nom}`);
  await expect(titre(page)).toHaveText(nom);
  await expect(page.getByRole('button', { name: 'Save', exact: true })).toBeVisible();
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  expect((await ctx.get(`/api/v1/repositories/${nom}`)).status()).toBe(404);
  await ctx.dispose();
});
