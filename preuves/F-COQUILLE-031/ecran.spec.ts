// F-COQUILLE-031 : champs décrits par le serveur (RG-COQUILLE-083, C42) sur « New capability », type « Global webhook » : les
// champs du type (Events, Address) sont dessinés d'après le serveur ; obligatoires laissés vides → « Required » sous chacun,
// aucune capacité créée ; adresse ftp:// → message du contrôle commun d'adresse web ; remplis → capacité créée (puis
// supprimée).
import { api, connecter, expect, test } from '../aide-ecrans';

test('Champs du serveur : obligatoires, adresse web, création', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const avant = ((await (await ctx.get('/api/v1/capabilities')).json()).items as { id: string; typeId: string }[])
    .filter((c) => c.typeId === 'webhook.global').map((c) => c.id);
  await connecter(page);
  await page.goto('/settings/capabilities/new');
  await page.locator('hds-select[name="typeId"] select').selectOption({ label: 'Global webhook' });
  const adresse = page.locator('hds-text-field').filter({ has: page.getByRole('textbox', { name: 'Address' }) });
  await expect(adresse.getByRole('textbox')).toBeVisible();
  await expect(page.getByText('Send an HTTP POST request to this address.')).toBeVisible();
  await expect(page.getByRole('group', { name: 'Events' })).toBeVisible();
  const creer = page.locator('form').getByRole('button', { name: /^Create/ });
  await creer.click();
  await expect(adresse.getByText('Required')).toBeVisible();
  await expect(page.getByRole('group', { name: 'Events' }).getByText('Required')).toBeVisible();
  await expect(page).toHaveURL(/\/settings\/capabilities\/new$/);
  await adresse.getByRole('textbox').fill('ftp://hooks.example.org');
  await creer.click();
  await expect(adresse.getByText('Enter a web address such as https://repo.example.org')).toBeVisible();
  await adresse.getByRole('textbox').fill('http://recepteur-webhooks:8080/preuve-f031');
  await page.getByRole('group', { name: 'Events' }).getByRole('checkbox', { name: 'audit' }).check();
  await creer.click();
  await expect(page).toHaveURL(/\/settings\/capabilities\/[^/]+$/);
  await expect(page).not.toHaveURL(/\/new$/);
  const apres = ((await (await ctx.get('/api/v1/capabilities')).json()).items as { id: string; typeId: string }[])
    .filter((c) => c.typeId === 'webhook.global' && !avant.includes(c.id));
  expect(apres).toHaveLength(1);
  expect((await ctx.delete(`/api/v1/capabilities/${apres[0].id}`, { headers: ctx.xsrf })).status()).toBe(204);
  await ctx.dispose();
});
