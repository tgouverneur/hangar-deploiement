// F-ADMIN-032 : audit du courriel (RG-ADMIN-029) : une modification de la configuration du courriel est inscrite (domaine
// « email », type « changed ») dans le journal d'audit de l'instance qui l'a faite, sans le mot de passe. La configuration
// de la démonstration est remise à la fin.
import { api, expect, test, unique, UTILISATEUR } from '../aide-ecrans';
import { audit } from '../aide-admin';

test('Audit : modification du courriel', async () => {
  const ctx = await api();
  const prefixe = unique('[Audit');
  const secret = unique('mdp-audit');
  const base = { enabled: true, host: 'mailpit', port: 1025, fromAddress: 'hangar@example.org', username: null,
    startTlsEnabled: false, startTlsRequired: false, sslOnConnectEnabled: false, sslCheckServerIdentityEnabled: false,
    useTruststore: false };
  const debut = new Date().toISOString().replace('T', ' ').slice(0, 19);
  expect((await ctx.put('/api/v1/email', { headers: ctx.xsrf, data: { ...base, subjectPrefix: prefixe, password: secret } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/email', { headers: ctx.xsrf, data: { ...base, subjectPrefix: '[Hangar]', password: '' } })).status()).toBe(200);
  const tout = (await audit(ctx, '"domain":"email"')).filter((l) => l.timestamp >= debut);
  expect(tout.length).toBeGreaterThanOrEqual(2);
  for (const l of tout) {
    expect(l.type).toBe('changed');
    expect(l.initiator).toMatch(new RegExp(`^${UTILISATEUR.replace(/\./g, '\\.')}/`));
    expect(JSON.stringify(l)).not.toContain(secret);
  }
  await ctx.dispose();
});
