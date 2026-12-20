// F-SECURITE-100 : journalisation des connexions réussies et échouées (RG-SECURITE-136) ; même parcours que F-SECURITE-085 : un échec pour identifiants faux est inscrit au journal
// d'audit d'ADMIN (security.user / authentication : utilisateur, adresse, navigateur, chemin) ; une connexion réussie ne l'est pas.
import { request } from '@playwright/test';
import { audit } from '../aide-admin';
import { api, expect, test, unique } from '../aide-ecrans';

test('Audit : échec de connexion inscrit, succès non inscrit', async () => {
  const ctx = await api();
  const u = unique('a100');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: u, firstName: 'Essai', lastName: 'Audit', email: 'audit@example.org', status: 'active', password: 'preuve-audit-100',
    roles: ['demo-dev'] } })).status()).toBe(201);
  const essai = await request.newContext({ baseURL: process.env['BASE_URL'], userAgent: `preuve-${u}` });
  await essai.get('/api/v1/session');
  expect((await essai.post('/api/v1/session', { data: { username: u, password: 'mot-de-passe-faux' } })).status()).toBe(401);
  expect((await essai.get('/api/v1/security/account', {
    headers: { Authorization: `Basic ${Buffer.from(`${u}:faux-encore`).toString('base64')}` } })).status()).toBe(401);
  expect((await essai.post('/api/v1/session', { data: { username: u, password: 'preuve-audit-100' } })).status()).toBe(200);
  await essai.dispose();

  const lignes = (await audit(ctx, u)).filter((l) => l.type === 'authentication');
  expect(lignes.length).toBeGreaterThanOrEqual(2);
  for (const l of lignes) {
    expect(l.domain).toBe('security.user');
    expect(l.attributes).toMatchObject({ userId: u, wasSuccessful: 'false', failureReasons: 'INCORRECT_CREDENTIALS' });
    expect(l.attributes.remoteIp).toBeTruthy();
    expect(l.attributes.userAgent).toBe(`preuve-${u}`);
  }
  expect(lignes.map((l) => l.attributes.path)).toEqual(expect.arrayContaining(['/api/v1/session', '/api/v1/security/account']));
  expect(lignes.filter((l) => l.attributes.wasSuccessful !== 'false')).toEqual([]);
  await ctx.delete(`/api/v1/security/users/local/${u}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
