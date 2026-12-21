// F-SECURITE-032 : preuve d'écran (Playwright), contre la pile et l'OpenLDAP de la démonstration. LDAP : la liste montre
// « Demo directory » et son adresse ; l'annuaire s'ouvre ; « Verify connection » (mot de passe enregistré, F-SECURITE-039)
// l'atteint ; « Verify user mapping » (F-SECURITE-040) trouve ldapuser et ldapdan ; « Verify login » (F-SECURITE-041) avec
// un mauvais mot de passe est refusé, et le mot de passe tapé n'est pas gardé. Rien n'est enregistré.
import { connecter, expect, test } from '../aide-ecrans';

test('LDAP : annuaire de la démonstration, vérifications contre OpenLDAP', async ({ page }) => {
  await connecter(page, undefined, undefined, '/access/ldap');
  await expect(page.getByRole('heading', { level: 1, name: 'LDAP' })).toBeVisible();
  await expect(page.getByText('ldap://openldap:389/dc=example,dc=org')).toBeVisible();
  await page.getByRole('link', { name: 'Demo directory' }).click();
  await expect(page).toHaveURL(/\/access\/ldap\/ldap-\d+$/);
  await expect(page.getByLabel('Host')).toHaveValue('openldap');

  await page.getByRole('button', { name: 'Verify connection' }).click();
  await expect(page.getByText('ldap://openldap:389/dc=example,dc=org').first()).toBeVisible();
  await expect(page.getByText(/reached/)).toBeVisible();

  await page.getByRole('tab', { name: 'Users and groups' }).click();
  await page.getByRole('button', { name: 'Verify user mapping' }).click();
  await expect(page.getByRole('cell', { name: 'ldapuser', exact: true })).toBeVisible();
  await expect(page.getByRole('cell', { name: 'ldapdan', exact: true })).toBeVisible();
  await expect(page.getByRole('cell', { name: 'ldapuser@example.org' })).toBeVisible();

  await page.getByRole('button', { name: 'Verify login' }).click();
  const fenetre = page.getByRole('dialog', { name: 'Verify login' });
  await fenetre.getByLabel('Directory username').fill('ldapuser');
  await fenetre.getByLabel('Directory password').fill('faux-mot-de-passe-de-preuve');
  await fenetre.getByLabel('Directory password').press('Enter');
  await expect(page.getByText('The directory refused this user name or password.')).toBeVisible();
  await page.getByRole('button', { name: 'Verify login' }).click();
  await expect(page.getByRole('dialog', { name: 'Verify login' }).getByLabel('Directory password')).toHaveValue('');
});
