// F-COQUILLE-034 : case « Trusted certificates » et « Show certificate » (RG-COQUILLE-087, RG-COQUILLE-086) dans la fiche d'un
// serveur LDAP (SECURITE), protocole ldaps : la case se coche (« Trust certificates kept by Hangar ») ; « Show certificate »
// ouvre la fenêtre commune « Certificate » (F-COQUILLE-033) pour l'adresse saisie, qui montre l'erreur du serveur telle
// quelle (hôte inconnu) ; « Close » la ferme. Rien n'est enregistré.
import { connecter, expect, test } from '../aide-ecrans';

test('Trusted certificates : case et fenêtre du certificat', async ({ page }) => {
  await connecter(page);
  await page.goto('/access/ldap/new');
  await page.locator('hds-select[name="protocol"] select').selectOption('ldaps');
  await page.locator('hds-text-field[name="host"]').getByRole('textbox').fill('annuaire.nexiste.example.org');
  const caseConfiance = page.getByRole('checkbox', { name: /Trusted certificates/ });
  await expect(caseConfiance).toBeEnabled();
  await expect(page.getByText('Trust certificates kept by Hangar')).toBeVisible();
  await caseConfiance.check();
  await expect(caseConfiance).toBeChecked();
  await page.getByRole('button', { name: 'Show certificate' }).click();
  const fenetre = page.getByRole('dialog', { name: 'Certificate' });
  await expect(fenetre).toBeVisible();
  await expect(fenetre.getByText(/annuaire\.nexiste\.example\.org/)).toBeVisible();
  await fenetre.getByRole('button', { name: 'Close' }).first().click();
  await expect(fenetre).toHaveCount(0);
});
