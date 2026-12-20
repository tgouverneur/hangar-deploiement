// F-SECURITE-012 : preuve d'écran (Playwright), contre la pile. Edit role : description et rôle contenu changés à l’écran, relus par l’API.
import { api, connecter, expect, invite, message, test, unique } from '../aide-ecrans';

test('Edit role : description et rôle contenu changés à l’écran, relus par l’API', async ({ page }) => {  const ctx = await api();
  const id = unique('r12');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id, name: 'Role ecran', description: 'avant', source: 'local', privileges: ['demo-deploy'], roles: [] } })).status()).toBe(201);

  await connecter(page, undefined, undefined, `/access/roles/${id}`);
  await page.getByLabel('Role description').fill('après');
  await page.getByRole('checkbox', { name: 'demo-dev' }).check();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(message(page)).toContainText('Role Role ecran saved');
  const r = await (await ctx.get(`/api/v1/security/roles/${id}`)).json();
  expect(r.description).toBe('après');
  expect(r.roles).toEqual(['demo-dev']);
  await ctx.delete(`/api/v1/security/roles/${id}`, { headers: ctx.xsrf });
});
