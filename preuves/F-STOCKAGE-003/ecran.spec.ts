// F-STOCKAGE-003 : preuve d'écran, même parcours que F-STOCKAGE-002 : liste, création File, modification (alerte d'usage), suppression.
// (002), le modifier avec une alerte d'usage (003), le supprimer après confirmation (004). Relu par l'API à chaque pas.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Stockages : créer un stockage File, poser une alerte, le supprimer', async ({ page }) => {
  test.setTimeout(60_000);
  const nom = unique('preuve-st');
  const ctx = await api();
  await connecter(page);
  await page.goto('/admin/blob-stores');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Storage');
  await expect(page.getByRole('link', { name: 'default', exact: true })).toBeVisible();
  await expect(page.getByRole('link', { name: 'demo-group', exact: true })).toBeVisible();

  await page.getByRole('link', { name: 'New storage' }).click();
  await page.getByLabel('Kind').selectOption('file');
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await expect(page.getByLabel('Path')).toHaveValue(new RegExp(`${nom}$`));
  await page.getByRole('button', { name: 'Create storage' }).click();
  await expect(page).toHaveURL(/\/admin\/blob-stores$/);
  await expect(page.locator('hds-alert.app-notice')).toContainText(`Storage ${nom} created`);
  expect((await ctx.get(`/api/v1/storages/${nom}`)).status()).toBe(200);

  // Mis en marche par les deux instances en 5 s au plus (D-009).
  await new Promise((ok) => setTimeout(ok, 2000));
  await page.getByRole('link', { name: nom, exact: true }).click();
  await expect(page).toHaveURL(new RegExp(`/admin/blob-stores/${nom}$`));
  await page.getByRole('group', { name: 'Usage alert' }).getByRole('checkbox', { name: 'On' }).check();
  await page.getByLabel('Limit (MB)').fill('3');
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  await page.getByRole('dialog', { name: 'Save storage settings?' }).getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText(`Storage ${nom} saved`);
  const lu = await (await ctx.get(`/api/v1/storages/${nom}`)).json();
  expect(lu.usageAlert).toEqual({ kind: 'usedSpace', limitBytes: 3145728 });

  await page.getByRole('link', { name: nom, exact: true }).click();
  await page.getByRole('button', { name: 'Delete' }).click();
  await page.getByRole('alertdialog', { name: 'Delete storage?' }).getByRole('button', { name: 'Delete' }).click();
  await expect(page).toHaveURL(/\/admin\/blob-stores$/);
  await expect(page.locator('hds-alert.app-notice')).toContainText(`Storage ${nom} deleted`);
  expect((await ctx.get(`/api/v1/storages/${nom}`)).status()).toBe(404);
  await ctx.dispose();
});
