// F-DEPOTS-039 : preuve d'écran (Playwright), contre la pile. Formulaire d'un dépôt docker group : création par l'écran,
// relu par l'API, rouvert à l'écran (vue et modification), puis supprimé par l'API.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, champ, liste, supprimer, titre } from '../aide-depots';

test('Dépôt docker group : créé par son formulaire, relu, rouvert', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = unique('preuve-docker-group');
  await connecter(page, undefined, undefined, '/admin/repositories/new');
  await expect(titre(page)).toHaveText('Choose a format and kind');
  await page.getByRole('link', { name: /^docker \(group\)/ }).click();
  await expect(titre(page)).toHaveText('New docker group repository');
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await liste(page, 'storageName').selectOption('default');
  // Un groupe a au moins un membre (règle de l'écran) : le premier dépôt du même format proposé.
  await liste(page, 'available').selectOption({ index: 1 });
  await page.getByRole('button', { name: 'Add', exact: true }).click();
  await page.getByRole('button', { name: 'Create', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/repositories$/);
  await expect(avis(page)).toContainText(`Repository ${nom} created.`);
  const r = await ctx.get(`/api/v1/repositories/${nom}`);
  expect(r.status()).toBe(200);
  const lu = await r.json();
  expect(lu.group.memberNames.length).toBe(1);
  expect([lu.format, lu.kind, lu.online, lu.storage.name]).toEqual(['docker', 'group', true, 'default']);
  await page.goto(`/admin/repositories/${nom}`);
  await expect(titre(page)).toHaveText(nom);
  await expect(page.getByRole('button', { name: 'Save', exact: true })).toBeVisible();
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  expect((await ctx.get(`/api/v1/repositories/${nom}`)).status()).toBe(404);
  await ctx.dispose();
});
