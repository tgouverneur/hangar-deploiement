// F-SECURITE-095 : audit des certificats de confiance (RG-SECURITE-137) : ajout et retrait inscrits au journal d'audit d'ADMIN
// (security.sslcertificate : sujet, émetteur). Certificat fictif auto-signé de preuve-securite.example.org (RFC 2606).
import { audit } from '../aide-admin';
import { api, expect, test } from '../aide-ecrans';

const PEM = "-----BEGIN CERTIFICATE-----\nMIIB6TCCAY+gAwIBAgIUO2Ov3yBovG8xiIDykCbz0+5KH1swCgYIKoZIzj0EAwIw\nSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUub3JnMRAwDgYDVQQK\nDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMB4XDTI2MTIyMDIzNDE1MFoXDTM2\nMTIxNzIzNDE1MFowSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUu\nb3JnMRAwDgYDVQQKDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMFkwEwYHKoZI\nzj0CAQYIKoZIzj0DAQcDQgAEAJRFgjitjN3LEI7s6twPZmIoGp2avL552BITrQgN\nUnP14Ij+Ur4ptkUJkSzdK0jOWqfb2xOv2+nFzYMVZuYAcqNTMFEwHQYDVR0OBBYE\nFAOdKrqYF41izepMTE6uSqaSQNLLMB8GA1UdIwQYMBaAFAOdKrqYF41izepMTE6u\nSqaSQNLLMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIgEYDgZ0BZ\nYPJaM/jUpZJbXfYrpQU5OM9I6je4aqSvx7ICIQCgaVaOw/tIuikaL7dg4QxWJeD/\nX8yRWTVbfRoCg6h23w==\n-----END CERTIFICATE-----\n";
const ID = 'c420363a97f93d0a7922522a784c65dbdec032a9';

test('Audit : certificat ajouté puis retiré', async () => {
  const ctx = await api();
  await ctx.delete(`/api/v1/security/certificates/${ID}`, { headers: ctx.xsrf });
  expect((await ctx.post('/api/v1/security/certificates', { headers: ctx.xsrf, data: { pem: PEM } })).status()).toBe(201);
  expect((await ctx.delete(`/api/v1/security/certificates/${ID}`, { headers: ctx.xsrf })).status()).toBe(204);
  // Les deux journaux sont mis bout à bout : lignes remises dans l'ordre du temps, les deux dernières sont celles-ci.
  const lignes = (await audit(ctx, 'preuve-securite.example.org')).filter((l) => l.domain === 'security.sslcertificate')
    .sort((a, b) => a.timestamp.localeCompare(b.timestamp)).slice(-2);
  expect(lignes.map((l) => l.type)).toEqual(['created', 'deleted']);
  expect(JSON.stringify(lignes[0].attributes)).toContain('preuve-securite.example.org');
  expect(lignes[0].context).toBe('preuve-securite.example.org');
  await ctx.dispose();
});
