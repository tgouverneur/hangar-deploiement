// F-SECURITE-023 : preuve d'écran (Playwright), contre la pile. SSL certificates : ajout d'un PEM (F-SECURITE-025) avec aperçu,
// liste triée où il paraît, détail (F-SECURITE-026), retrait après confirmation (F-SECURITE-027) et message. Certificat fictif
// auto-signé de preuve-securite.example.org (RFC 2606).
import { champ, liste } from '../aide-depots';
import { api, connecter, expect, message, test } from '../aide-ecrans';

const PEM = "-----BEGIN CERTIFICATE-----\nMIIB6TCCAY+gAwIBAgIUO2Ov3yBovG8xiIDykCbz0+5KH1swCgYIKoZIzj0EAwIw\nSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUub3JnMRAwDgYDVQQK\nDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMB4XDTI2MTIyMDIzNDE1MFoXDTM2\nMTIxNzIzNDE1MFowSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUu\nb3JnMRAwDgYDVQQKDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMFkwEwYHKoZI\nzj0CAQYIKoZIzj0DAQcDQgAEAJRFgjitjN3LEI7s6twPZmIoGp2avL552BITrQgN\nUnP14Ij+Ur4ptkUJkSzdK0jOWqfb2xOv2+nFzYMVZuYAcqNTMFEwHQYDVR0OBBYE\nFAOdKrqYF41izepMTE6uSqaSQNLLMB8GA1UdIwQYMBaAFAOdKrqYF41izepMTE6u\nSqaSQNLLMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIgEYDgZ0BZ\nYPJaM/jUpZJbXfYrpQU5OM9I6je4aqSvx7ICIQCgaVaOw/tIuikaL7dg4QxWJeD/\nX8yRWTVbfRoCg6h23w==\n-----END CERTIFICATE-----\n";
const ID = 'c420363a97f93d0a7922522a784c65dbdec032a9';

test('SSL certificates : ajouter un PEM, le voir, le retirer', async ({ page }) => {
  const ctx = await api();
  await ctx.delete(`/api/v1/security/certificates/${ID}`, { headers: ctx.xsrf });
  await connecter(page, undefined, undefined, '/access/ssl');
  await expect(page.getByRole('heading', { level: 1, name: 'SSL certificates' })).toBeVisible();
  await page.getByRole('link', { name: 'Add certificate' }).click();
  await expect(page).toHaveURL(/\/access\/ssl\/add$/);
  await liste(page, 'from').selectOption({ label: 'From pasted PEM text' });
  await champ(page, 'pem').fill(PEM);
  await page.getByRole('button', { name: 'Read certificate' }).click();
  await expect(page.getByRole('heading', { name: 'Certificate read' })).toBeVisible();
  await expect(page.getByText('preuve-securite.example.org').first()).toBeVisible();
  await page.getByRole('button', { name: 'Add to trusted certificates' }).click();
  await expect(message(page)).toContainText('Certificate preuve-securite.example.org trusted');

  await page.goto('/access/ssl');
  const lien = page.getByRole('link', { name: 'preuve-securite.example.org' });
  await expect(lien).toBeVisible();
  await lien.click();
  await expect(page).toHaveURL(new RegExp(`/access/ssl/${ID}$`));
  await expect(page.getByRole('heading', { level: 1, name: 'preuve-securite.example.org' })).toBeVisible();
  await expect(page.getByText('C4:20:36:3A:97:F9:3D:0A:79:22:52:2A:78:4C:65:DB:DE:C0:32:A9')).toBeVisible();

  await page.getByRole('button', { name: 'Remove certificate' }).click();
  const d = page.getByRole('alertdialog', { name: 'Stop trusting this certificate?' });
  await d.getByRole('button', { name: 'Remove certificate' }).click();
  await expect(page).toHaveURL(/\/access\/ssl$/);
  await expect(message(page)).toContainText('Certificate preuve-securite.example.org no longer trusted');
  await expect(page.getByRole('link', { name: 'preuve-securite.example.org' })).toHaveCount(0);
  expect((await ctx.get(`/api/v1/security/certificates/${ID}`)).status()).toBe(404);
  await ctx.dispose();
});
