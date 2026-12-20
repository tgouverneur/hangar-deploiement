// F-SECURITE-019 : preuve d'écran (Playwright), contre la pile. Edit privilege : description changée à l’écran ; nom figé.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Edit privilege : description changée à l’écran ; nom figé', async ({ page }) => {  const ctx = await api();
  const nom = unique('p19');
  expect((await ctx.post('/api/v1/security/privileges', { headers: ctx.xsrf, data: {
    name: nom, description: 'avant', type: 'wildcard', properties: { pattern: 'ecran:read' } } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/privileges/${nom}`);
  await expect(page.getByLabel('Name')).not.toBeEditable();
  await page.getByLabel('Description').fill('après');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText(`Privilege ${nom} saved`);
  expect((await (await ctx.get(`/api/v1/security/privileges/${nom}`)).json()).description).toBe('après');
  await ctx.delete(`/api/v1/security/privileges/${nom}`, { headers: ctx.xsrf });
});
