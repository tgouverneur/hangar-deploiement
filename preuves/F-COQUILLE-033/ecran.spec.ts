// preuve: seule
// F-COQUILLE-033 : fenêtre « Certificate » sur un vrai certificat distant, le serveur TLS d'essai de la pile (Q-COQUILLE-009,
// [serveur-tls]) ; cas C69 (approuver puis retirer, RG-COQUILLE-085) et C70 (ldaps sans port lu sur 636, RG-COQUILLE-086,
// Q-COQUILLE-006). Fiche d'un serveur LDAP (seul écran qui ouvre la fenêtre), protocole ldaps, hôte serveur-tls, port effacé :
// l'adresse est ldaps://serveur-tls ; la fenêtre montre le certificat de l'unité « LDAPS » (port 636), son empreinte (celle
// que rend l'API pour le port 636) et l'avertissement ; « Trust this certificate » l'ajoute au magasin (lu par l'API) ;
// rouverte, elle dit « Hangar already trusts this certificate. » et « Stop trusting this certificate » le retire (404 par
// l'API). Seule : le magasin de confiance est commun à la pile. Rien d'autre n'est enregistré (la fiche LDAP n'est pas sauvée).
import { api, connecter, expect, message, test } from '../aide-ecrans';

test('Certificate : lire, approuver puis retirer le certificat de ldaps://serveur-tls', async ({ page }) => {
  const ctx = await api();
  const apercu = await ctx.post('/api/v1/security/certificates/preview-server', {
    headers: ctx.xsrf, data: { host: 'serveur-tls', port: 636 },
  });
  expect(apercu.status()).toBe(200);
  const c = await apercu.json();
  expect(c.subject.organizationalUnit).toBe('LDAPS');
  if (c.alreadyTrusted) {
    // Reste d'une passe interrompue : on repart d'un certificat absent du magasin.
    expect((await ctx.delete(`/api/v1/security/certificates/${c.id}`, { headers: ctx.xsrf })).status()).toBe(204);
  }

  await connecter(page);
  await page.goto('/access/ldap/new');
  await page.locator('hds-select[name="protocol"] select').selectOption('ldaps');
  await page.locator('hds-text-field[name="host"] input').fill('serveur-tls');
  await page.locator('hds-text-field[name="port"] input').fill('');
  const fenetre = page.getByRole('dialog', { name: 'Certificate' });

  // C70 et C69 : lecture du certificat du port 636, pas encore approuvé.
  await page.getByRole('button', { name: 'Show certificate' }).click();
  await expect(fenetre).toBeVisible();
  await expect(fenetre.getByText('Hangar fetched this certificate over a connection it does not trust yet. Check every detail before trusting it.')).toBeVisible();
  await expect(fenetre.getByText(c.fingerprint, { exact: true })).toBeVisible();
  await expect(fenetre.getByText(/Hangar essai/).first()).toBeVisible();
  await expect(fenetre.getByText(/LDAPS/).first()).toBeVisible();
  await expect(fenetre.getByText(/HTTPS/)).toHaveCount(0);
  await expect(fenetre.getByText('Hangar already trusts this certificate.')).toHaveCount(0);
  await fenetre.getByRole('button', { name: 'Trust this certificate' }).click();
  await expect(fenetre).toHaveCount(0);
  await expect(message(page)).toContainText('Certificate serveur-tls trusted');
  expect((await ctx.get(`/api/v1/security/certificates/${c.id}`)).status()).toBe(200);

  // Rouverte : déjà approuvé, on le retire.
  await page.getByRole('button', { name: 'Show certificate' }).click();
  await expect(fenetre).toBeVisible();
  await expect(fenetre.getByText('Hangar already trusts this certificate.')).toBeVisible();
  await fenetre.getByRole('button', { name: 'Stop trusting this certificate' }).click();
  await expect(fenetre).toHaveCount(0);
  await expect(message(page)).toContainText('Certificate serveur-tls no longer trusted');
  expect((await ctx.get(`/api/v1/security/certificates/${c.id}`)).status()).toBe(404);

  // Rouverte encore : de nouveau à approuver.
  await page.getByRole('button', { name: 'Show certificate' }).click();
  await expect(fenetre.getByRole('button', { name: 'Trust this certificate' })).toBeVisible();
  await fenetre.getByRole('button', { name: 'Close' }).first().click();
  await expect(fenetre).toHaveCount(0);
  await ctx.dispose();
});
