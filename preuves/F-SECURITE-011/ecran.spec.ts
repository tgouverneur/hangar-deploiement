// F-SECURITE-011 : preuve d'écran (Playwright), contre la pile. Create role : créé à l’écran avec un privilège choisi, relu par l’API.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Create role : créé à l’écran avec un privilège choisi, relu par l’API', async ({ page }) => {
  const id = unique('r11');
  await connecter(page, undefined, undefined, '/access/roles/new');
  await page.getByLabel('Role ID').fill(id);
  await page.getByLabel('Role name').fill('Role ecran');
  await page.getByRole('checkbox', { name: 'demo-deploy' }).check();
  await page.getByRole('button', { name: 'Create role' }).click();
  await expect(message(page)).toContainText('Role Role ecran created');
  const ctx = await api();
  expect((await (await ctx.get(`/api/v1/security/roles/${id}`)).json()).privileges).toEqual(['demo-deploy']);
  await ctx.delete(`/api/v1/security/roles/${id}`, { headers: ctx.xsrf });
});
