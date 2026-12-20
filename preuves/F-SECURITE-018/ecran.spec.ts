// F-SECURITE-018 : preuve d'écran (Playwright), contre la pile. Create privilege (wildcard) à l’écran, relu par l’API.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Create privilege (wildcard) à l’écran, relu par l’API', async ({ page }) => {
  const nom = unique('p18');
  await connecter(page, undefined, undefined, '/access/privileges/new');
  await page.getByLabel('Type').selectOption({ label: 'Wildcard' });
  await page.getByLabel('Name').fill(nom);
  await page.getByRole('textbox', { name: /pattern/i }).fill('ecran:read');
  await page.getByRole('button', { name: 'Create privilege' }).click();
  await expect(message(page)).toContainText(`Privilege ${nom} created`);
  const ctx = await api();
  expect((await (await ctx.get(`/api/v1/security/privileges/${nom}`)).json()).permission).toBe('ecran:read');
  await ctx.delete(`/api/v1/security/privileges/${nom}`, { headers: ctx.xsrf });
});
