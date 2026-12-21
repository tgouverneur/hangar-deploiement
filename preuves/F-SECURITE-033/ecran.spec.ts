// F-SECURITE-033 : preuve d'écran (Playwright), contre la pile. LDAP : « Add directory », connexion anonyme à l'OpenLDAP de
// la pile, « Users and groups » depuis un modèle (F-SECURITE-035), « Create directory » : message, l'annuaire paraît en
// dernier dans la liste ; ouvert, « Delete directory » après confirmation (F-SECURITE-036) : message, il disparaît.
import { api, connecter, expect, message, test, unique } from '../aide-ecrans';

test('LDAP : ajouter un annuaire depuis un modèle, puis le supprimer', async ({ page }) => {
  const nom = unique('Proof directory');
  await connecter(page, undefined, undefined, '/access/ldap');
  await page.getByRole('link', { name: 'Add directory' }).click();
  await expect(page).toHaveURL(/\/access\/ldap\/new$/);
  await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
  await page.getByLabel('Host').fill('openldap');
  await expect(page.getByLabel('Port')).toHaveValue('389');
  await page.getByLabel('Search base').fill('dc=example,dc=org');
  await page.getByLabel('Authentication method').selectOption({ label: 'Anonymous' });
  await page.getByRole('tab', { name: 'Users and groups' }).click();
  await page.getByLabel('Configuration template').selectOption('posix-static');
  await expect(page.getByLabel('Group object class')).toHaveValue('posixGroup');
  await page.getByRole('button', { name: 'Create directory' }).click();
  await expect(page).toHaveURL(/\/access\/ldap$/);
  await expect(message(page)).toContainText(`Directory ${nom} created`);
  const lien = page.getByRole('link', { name: nom });
  await expect(lien).toBeVisible();

  const ctx = await api();
  const liste = await (await ctx.get('/api/v1/security/ldap/servers')).json();
  const cree = liste.items.find((i: { name: string }) => i.name === nom);
  expect(cree.order).toBe(liste.items.length);

  await lien.click();
  await page.getByRole('button', { name: 'Delete directory' }).click();
  const d = page.getByRole('alertdialog', { name: `Delete directory ${nom}?` });
  await d.getByRole('button', { name: 'Delete directory' }).click();
  await expect(page).toHaveURL(/\/access\/ldap$/);
  await expect(message(page)).toContainText(`Directory ${nom} deleted`);
  await expect(page.getByRole('link', { name: nom })).toHaveCount(0);
  expect((await ctx.get(`/api/v1/security/ldap/servers/${cree.id}`)).status()).toBe(404);
  await ctx.dispose();
});
