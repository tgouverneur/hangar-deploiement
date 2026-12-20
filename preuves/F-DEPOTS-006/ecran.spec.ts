// F-DEPOTS-006 : preuve d'écran (Playwright), contre la pile. Créer un dépôt : formulaire raw hosted, nom refusé s'il existe
// déjà (casse ignorée, message du serveur sous le champ), puis création ; le dépôt sert un fichier aussitôt vu (D-009).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, liste, supprimer, vu } from '../aide-depots';

test('Créer un dépôt raw hosted : doublon refusé, puis créé et servi', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = unique('preuve-cree');
  await connecter(page, undefined, undefined, '/admin/repositories/new/raw/hosted');
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill('DEMO-RAW');
  await liste(page, 'storageName').selectOption('default');
  await page.getByRole('button', { name: 'Create', exact: true }).click();
  await expect(page.locator('hds-text-field[name="name"]')).toContainText('This name is already taken (case is ignored).');
  await expect(page).toHaveURL(/\/new\/raw\/hosted$/);
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await page.getByRole('button', { name: 'Create', exact: true }).click();
  await expect(avis(page)).toContainText(`Repository ${nom} created.`);
  await vu(ctx, nom);
  expect((await ctx.put(`/repository/${nom}/preuve.txt`, { headers: basic(), data: 'preuve' })).status()).toBe(201);
  expect(await (await ctx.get(`/repository/${nom}/preuve.txt`)).text()).toBe('preuve');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
