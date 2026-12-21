// F-STOCKAGE-007 : preuve d'écran (Playwright), contre la pile. Stockage S3, adresse S3 obligatoire (Q-STOCKAGE-007,
// RG-STOCKAGE-042, cas S13) : le champ « S3 address » est marqué obligatoire ; « Create storage » sans adresse ne crée rien
// (le formulaire reste ouvert, le champ manque) et le stockage n'existe pas. Le refus du serveur (400 sur
// s3.connection.address) et la modification qui vide l'adresse (S54) sont prouvés par l'API : s3-options.hurl,
// F-STOCKAGE-037/s13-sans-droit.hurl, F-STOCKAGE-038/s54-sans-droit.hurl (le compte de MinIO n'est pas passé aux preuves
// d'écran).
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Stockage S3 : adresse obligatoire à la création (S13)', async ({ page }) => {
  test.setTimeout(60_000);
  const nom = unique('preuve-s13');
  const ctx = await api();
  await connecter(page);
  await page.goto('/admin/blob-stores');
  await page.getByRole('link', { name: 'New storage' }).click();
  await page.getByLabel('Kind').selectOption('s3');
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await page.getByRole('textbox', { name: 'Bucket', exact: true }).fill('hangar-ex4');
  await page.getByRole('textbox', { name: 'Access key', exact: true }).fill('cle-inconnue');
  const adresse = page.getByRole('textbox', { name: /S3 address/ });
  await expect(adresse).toHaveAttribute('required', '');
  await expect(adresse).toHaveValue('');
  await page.getByRole('button', { name: 'Create storage' }).click();
  // Refus du navigateur (champ obligatoire) ou du serveur (message sous le champ) : rien n'est créé.
  await expect(page).toHaveURL(/\/admin\/blob-stores\/(new|create)/);
  expect(await adresse.evaluate((e: HTMLInputElement) => e.validity.valueMissing)).toBe(true);
  expect((await ctx.get(`/api/v1/storages/${nom}`)).status()).toBe(404);
  await ctx.dispose();
});
