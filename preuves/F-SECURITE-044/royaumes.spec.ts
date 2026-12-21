// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-044 : enregistrer les royaumes actifs (RG-SECURITE-060, 061, 065), par l'API de la pile : ordre relu tel
// qu'enregistré ; royaume inconnu refusé ; une liste sans royaume qui connecte un administrateur refusée (« user-token » seul) ;
// retirer le royaume des jetons : un jeton existant est refusé sur chaque instance en 5 s (D-009) ; le remettre : accepté.
// Remis à l'état de la démonstration (local, puis user-token). Le retrait du royaume local n'est pas jouable tant qu'aucun
// autre royaume de connexion (LDAP, SAML, OAuth 2.0) n'existe : la liste serait refusée.
import { request } from '@playwright/test';
import { MOT_DE_PASSE, UTILISATEUR, api, expect, test } from '../aide-ecrans';

const attendre = () => new Promise((ok) => setTimeout(ok, 5500));

test('Royaumes : ordre, refus, jeton refusé quand son royaume est retiré', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  let r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['user-token', 'local-authenticating'] } });
  expect(r.status()).toBe(200);
  expect((await r.json()).active).toEqual(['user-token', 'local-authenticating']);
  expect((await (await ctx.get('/api/v1/security/realms')).json()).active).toEqual(['user-token', 'local-authenticating']);
  r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'inconnu-044'] } });
  expect(r.status()).toBe(400);
  expect((await r.json()).errors[0].code).toBe('securite.realms.active.unknown');
  r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['user-token'] } });
  expect(r.status()).toBe(400);
  expect((await r.json()).errors[0].code).toBe('securite.realms.active.none');

  const t = await ctx.post('/api/v1/ui/password-confirmations', { headers: ctx.xsrf, data: { username: UTILISATEUR, password: MOT_DE_PASSE } });
  expect(t.status()).toBe(201);
  const j = await ctx.post('/api/v1/security/account/token/reveal', { headers: ctx.xsrf, data: { ticket: (await t.json()).ticket } });
  expect([200, 201]).toContain(j.status());
  const { nameCode, passCode } = await j.json();
  const jeton = await request.newContext({ baseURL: process.env['BASE_URL'],
    extraHTTPHeaders: { Authorization: `Basic ${Buffer.from(`${nameCode}:${passCode}`).toString('base64')}` } });
  await attendre();
  expect((await jeton.get('/api/v1/security/account')).status()).toBe(200);

  r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating'] } });
  expect(r.status()).toBe(200);
  await attendre();
  // Deux requêtes : le répartiteur les envoie à l'une puis à l'autre instance.
  expect((await jeton.get('/api/v1/security/account')).status()).toBe(401);
  expect((await jeton.get('/api/v1/security/account')).status()).toBe(401);

  r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role'] } });
  expect(r.status()).toBe(200);
  await attendre();
  expect((await jeton.get('/api/v1/security/account')).status()).toBe(200);
  expect((await jeton.get('/api/v1/security/account')).status()).toBe(200);
  await jeton.dispose();
  await ctx.dispose();
});
