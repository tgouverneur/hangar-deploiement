// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-009 : preuve d'écran (Playwright), contre la pile. Fiche d'un utilisateur : « Reset user token », confirmation,
// message ; son jeton ne s'authentifie plus. Jetons actifs et royaume user-token (état de la démonstration).
import { request } from '@playwright/test';
import { api, connecter, expect, message, test, unique } from '../aide-ecrans';

/** Un rôle d'essai qui donne « mon jeton » (usertoken-current:read) en plus de demo-dev. */
async function roleJeton(ctx: Awaited<ReturnType<typeof api>>) {
  const id = unique('rj');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id, name: id, description: 'Preuve', source: 'local', privileges: ['hangar-usertoken-current-read'], roles: ['demo-dev'] } })).status()).toBe(201);
  return id;
}


test('Users : réinitialiser le jeton d’un utilisateur', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const role = await roleJeton(ctx);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role'] } })).status()).toBe(200);
  const id = unique('e9');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-ecran-9', roles: [role] } })).status()).toBe(201);
  await new Promise((ok) => setTimeout(ok, 5500));
  const lui = await request.newContext({ baseURL: process.env['BASE_URL'] });
  await lui.get('/api/v1/session');
  expect((await lui.post('/api/v1/session', { data: { username: id, password: 'preuve-ecran-9' } })).status()).toBe(200);
  const x = { 'X-XSRF-TOKEN': (await lui.storageState()).cookies.find((k) => k.name === 'XSRF-TOKEN')?.value ?? '' };
  const t = await lui.post('/api/v1/ui/password-confirmations', { headers: x, data: { username: id, password: 'preuve-ecran-9' } });
  const j = await (await lui.post('/api/v1/security/account/token/reveal', { headers: x, data: { ticket: (await t.json()).ticket } })).json();
  await lui.dispose();
  const avec = await request.newContext({ baseURL: process.env['BASE_URL'],
    extraHTTPHeaders: { Authorization: `Basic ${Buffer.from(`${j.nameCode}:${j.passCode}`).toString('base64')}` } });
  expect((await avec.get('/api/v1/security/account')).status()).toBe(200);

  await connecter(page, undefined, undefined, `/access/users/local/${id}`);
  await page.getByRole('button', { name: 'Reset user token' }).click();
  const d = page.getByRole('alertdialog', { name: `Reset the user token of ${id}?` });
  await d.getByRole('button', { name: 'Reset user token' }).click();
  await expect(d).toHaveCount(0);
  await expect(message(page)).toContainText(`User token of ${id} reset`);
  expect((await avec.get('/api/v1/security/account')).status()).toBe(401);
  await avec.dispose();
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
  await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
