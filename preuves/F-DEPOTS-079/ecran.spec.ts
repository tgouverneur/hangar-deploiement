// F-DEPOTS-079 : preuve d'écran (Playwright), contre la pile. Nouvelle politique raw : critère d'âge, aperçu sur demo-raw
// (contenu réel), téléchargement du rapport CSV, création ; relue par l'API.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, liste, supprimer } from '../aide-depots';

test('Nouvelle politique de nettoyage : aperçu, CSV, création', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-net');
  await connecter(page, undefined, undefined, '/admin/cleanup-policies/new');
  await page.getByRole('textbox', { name: 'Name' }).fill(nom);
  await page.getByLabel('Format').selectOption('raw');
  await expect(page.getByLabel('Release type')).toHaveCount(0);
  await page.getByLabel('Published more than (days) ago').fill('90');
  await liste(page, 'previewRepository').selectOption('demo-raw');
  await page.getByRole('button', { name: 'Preview', exact: true }).click();
  await expect(page.getByText('No component matches.')).toBeVisible();
  const telechargement = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Download CSV report' }).click();
  expect((await telechargement).suggestedFilename()).toMatch(/\.csv$/);
  await page.getByRole('button', { name: 'Create policy' }).click();
  await expect(avis(page)).toContainText(`Cleanup policy ${nom} created.`);
  const lu = await (await ctx.get(`/api/v1/cleanup-policies/${nom}`)).json();
  expect([lu.format, lu.criteria.publishedMoreThanDays]).toEqual(['raw', 90]);
  await supprimer(ctx, `/api/v1/cleanup-policies/${nom}`);
  await ctx.dispose();
});
