// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-096 : audit des jetons utilisateur (RG-SECURITE-137) : réglages changés (configChanged), jeton créé (created),
// jeton d'un utilisateur supprimé (deleted), tous les jetons supprimés (purged), au journal d'audit d'ADMIN (domaine userToken).
// Réglages remis à ceux de la démonstration (actifs, 90 jours).
import { request } from '@playwright/test';
import { audit } from '../aide-admin';
import { api, expect, test, unique } from '../aide-ecrans';

/** Un rôle d'essai qui donne « mon jeton » (usertoken-current:read) en plus de demo-dev. */
async function roleJeton(ctx: Awaited<ReturnType<typeof api>>) {
  const id = unique('rj');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id, name: id, description: 'Preuve', source: 'local', privileges: ['hangar-usertoken-current-read'], roles: ['demo-dev'] } })).status()).toBe(201);
  return id;
}


test('Audit : réglages, création, suppression et purge des jetons', async () => {
  const ctx = await api();
  const role = await roleJeton(ctx);
  const u = unique('a96');
  const reglages = { enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 };
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: { ...reglages, expirationDays: 91 } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: reglages })).status()).toBe(200);
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: u, firstName: 'Essai', lastName: 'Audit', email: 'audit@example.org', status: 'active', password: 'preuve-audit-96',
    roles: [role] } })).status()).toBe(201);
  await new Promise((ok) => setTimeout(ok, 5500));
  const lui = await request.newContext({ baseURL: process.env['BASE_URL'] });
  await lui.get('/api/v1/session');
  expect((await lui.post('/api/v1/session', { data: { username: u, password: 'preuve-audit-96' } })).status()).toBe(200);
  const x = { 'X-XSRF-TOKEN': (await lui.storageState()).cookies.find((k) => k.name === 'XSRF-TOKEN')?.value ?? '' };
  const t = await lui.post('/api/v1/ui/password-confirmations', { headers: x, data: { username: u, password: 'preuve-audit-96' } });
  expect(t.status()).toBe(201);
  expect((await lui.post('/api/v1/security/account/token/reveal', { headers: x, data: { ticket: (await t.json()).ticket } })).status()).toBe(201);
  await lui.dispose();
  expect((await ctx.delete(`/api/v1/security/users/local/${u}/token`, { headers: ctx.xsrf })).status()).toBe(204);
  expect((await ctx.delete('/api/v1/security/user-tokens', { headers: ctx.xsrf })).status()).toBe(204);

  const jetons = (await audit(ctx, '"domain":"userToken"'));
  const de = jetons.filter((l) => l.attributes.username === u).sort((a, b) => a.timestamp.localeCompare(b.timestamp));
  expect(de.map((l) => l.type)).toEqual(['created', 'deleted']);
  expect(de[1].attributes.Deleted).toBe('1');
  expect(jetons.filter((l) => l.type === 'configChanged').map((l) => l.attributes['Expiration Days'])).toEqual(
    expect.arrayContaining(['91', '90']));
  expect(jetons.filter((l) => l.type === 'purged').length).toBeGreaterThanOrEqual(1);
  await ctx.delete(`/api/v1/security/users/local/${u}`, { headers: ctx.xsrf });
  await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
