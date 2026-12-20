// F-DEPOTS-007 : preuve d'écran (Playwright), contre la pile. Modifier un dépôt : décocher « Serving », enregistrer ; l'API le
// relit hors ligne et le dépôt ne sert plus (D-009 : vu en 5 s au plus).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { basic, depot, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Modifier un dépôt : hors service, relu et appliqué', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-modif')));
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/admin/repositories/${nom}`);
  await expect(titre(page)).toHaveText(nom);
  await page.getByLabel('Serving', { exact: true }).uncheck();
  const envoi = page.waitForRequest((r) => r.method() === 'PUT' && r.url().endsWith(`/api/v1/repositories/${nom}`));
  await page.getByRole('button', { name: 'Save', exact: true }).click();
  expect((await envoi).postDataJSON().online).toBe(false);
  await expect(page).toHaveURL(/\/admin\/repositories$/);
  expect((await (await ctx.get(`/api/v1/repositories/${nom}`)).json()).online).toBe(false);
  await new Promise((ok) => setTimeout(ok, 5000));
  for (let i = 0; i < 4; i++) {
    expect((await ctx.put(`/repository/${nom}/x.txt`, { headers: basic(), data: 'x' })).status()).not.toBe(201);
  }
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
