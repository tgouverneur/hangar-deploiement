// F-ADMIN-072 : preuve d'écran (Playwright), contre la pile. « Support ZIP » : une archive par instance, construite (F-ADMIN-073).
import { api, connecter, expect, test } from '../aide-ecrans';

test('Support ZIP : construire l’archive d’une instance', async ({ page }) => {
  test.setTimeout(90_000);
  await connecter(page);
  const depart = new Date().toISOString();
  await page.goto('/operations/support-zip');
  await page.getByRole('button', { name: 'Build new ZIP' }).first().click();
  const d = page.getByRole('dialog', { name: /Build a support ZIP of / });
  await d.getByRole('button', { name: 'Build support ZIP' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('Building started');
  const ctx = await api();
  await expect.poll(async () => {
    const zips = (await (await ctx.get('/api/v1/support-zips')).json()).items;
    return zips.some((z: { latest: { status: string; createdAt: string } | null }) =>
      z.latest !== null && z.latest.status === 'ready' && z.latest.createdAt >= depart);
  }, { timeout: 60_000 }).toBe(true);
  await ctx.dispose();
});
