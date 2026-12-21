// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-ADMIN-013 : preuve d'écran (Playwright), contre la pile. « Capabilities » : liste, création d'une capacité « Public
// address » (F-ADMIN-015), sa fiche, puis suppression (F-ADMIN-019).
import { api, connecter, expect, test } from '../aide-ecrans';

test('Capabilities : liste, créer « Public address », la supprimer', async ({ page }) => {
  const ctx = await api();
  for (const c of (await (await ctx.get('/api/v1/capabilities')).json()).items) {
    if (c.typeId === 'baseurl') await ctx.delete(`/api/v1/capabilities/${c.id}`, { headers: ctx.xsrf });
  }
  await connecter(page);
  await page.goto('/settings/capabilities');
  await expect(page.getByRole('link', { name: 'Audit trail' })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Task scheduler' })).toBeVisible();
  await page.getByRole('link', { name: 'New capability' }).click();
  await page.getByLabel('Kind of capability').selectOption('baseurl');
  await page.getByLabel('Address').fill('https://preuve.example.org');
  await page.getByRole('button', { name: 'Create capability' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Public address - https://preuve.example.org');
  await expect(page.locator('hds-alert.app-notice')).toContainText('Public address created');
  const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(liste.filter((c: { typeId: string }) => c.typeId === 'baseurl')).toHaveLength(1);
  await page.getByRole('button', { name: 'Delete' }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).click();
  await expect(page).toHaveURL(/\/settings\/capabilities$/);
  const apres = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(apres.filter((c: { typeId: string }) => c.typeId === 'baseurl')).toHaveLength(0);
  await ctx.dispose();
});
