// F-SECURITE-020 : preuve d'écran (Playwright), contre la pile. Delete privilege : confirmation, puis le privilège n’existe plus.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Delete privilege : confirmation, puis le privilège n’existe plus', async ({ page }) => {  const ctx = await api();
  const nom = unique('p20');
  expect((await ctx.post('/api/v1/security/privileges', { headers: ctx.xsrf, data: {
    name: nom, description: 'avant', type: 'wildcard', properties: { pattern: 'ecran:read' } } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/privileges/${nom}`);
  await page.getByRole('button', { name: 'Delete privilege' }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete privilege' }).click();
  await expect(message(page)).toContainText(`Privilege ${nom} deleted`);
  expect((await ctx.get(`/api/v1/security/privileges/${nom}`)).status()).toBe(404);
});
