// F-SECURITE-021 : preuve d'écran (Playwright), contre la pile. Create privilege de type Application (RG-SECURITE-041) : champs
// Domain et Actions fournis par le serveur (cases lues sur optionsPath) ; sans action : refus, rien créé ; avec read et update :
// créé, permission « <domaine>:read,update » relue par l'API.
import { api, connecter, expect, message, test, unique } from '../aide-ecrans';

test('Create privilege (application) à l’écran', async ({ page }) => {
  const nom = unique('p21');
  await connecter(page, undefined, undefined, '/access/privileges/new');
  await page.getByLabel('Type').selectOption({ label: 'Application' });
  await page.getByLabel('Name').fill(nom);
  await page.getByRole('textbox', { name: 'Domain' }).fill('preuve21');
  const actions = page.getByRole('group', { name: 'Actions' });
  await expect(actions.getByRole('checkbox')).toHaveCount(9);
  await page.getByRole('button', { name: 'Create privilege' }).click();
  await expect(actions.getByRole('alert')).toBeVisible();
  const ctx = await api();
  expect((await ctx.get(`/api/v1/security/privileges/${nom}`)).status()).toBe(404);
  await actions.getByRole('checkbox', { name: 'read', exact: true }).check();
  await actions.getByRole('checkbox', { name: 'update', exact: true }).check();
  await page.getByRole('button', { name: 'Create privilege' }).click();
  await expect(message(page)).toContainText(`Privilege ${nom} created`);
  const p = await (await ctx.get(`/api/v1/security/privileges/${nom}`)).json();
  expect(p.type).toBe('application');
  expect(p.permission).toBe('preuve21:read,update');
  await ctx.delete(`/api/v1/security/privileges/${nom}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
