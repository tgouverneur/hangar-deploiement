// F-COQUILLE-055 : contrôles de saisie communs à l'écran (RG-COQUILLE-092, RG-COQUILLE-091 ; C48). Email server : « Host »
// repo.example.org:8443 accepté, « mail host » et repo_example refusés par « This is not a valid host name. » pendant la
// saisie ; « From address » : « This is not an email address. » puis accepté ; rien n'est enregistré (Cancel).
import { connecter, expect, test } from '../aide-ecrans';

test('Contrôles de saisie : nom d’hôte et adresse électronique', async ({ page }) => {
  await connecter(page);
  await page.goto('/settings/email');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Email server');
  const champ = page.locator('hds-text-field[name="host"]');
  const hote = champ.getByRole('textbox');
  const refus = champ.getByText('This is not a valid host name.');
  await hote.fill('mail host');
  await expect(refus).toBeVisible();
  await hote.fill('repo.example.org:8443');
  await expect(refus).toHaveCount(0);
  await hote.fill('repo_example');
  await expect(refus).toBeVisible();
  await hote.fill('[2001:db8::1]:25');
  await expect(refus).toHaveCount(0);
  const de = page.locator('hds-text-field[name="fromAddress"]');
  await de.getByRole('textbox').fill('pas une adresse');
  await expect(de.getByText('This is not an email address.')).toBeVisible();
  await de.getByRole('textbox').fill('hangar@example.org');
  await expect(de.getByText('This is not an email address.')).toHaveCount(0);
  await page.getByRole('button', { name: 'Cancel', exact: true }).click();
});
