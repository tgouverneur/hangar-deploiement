// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-054 : preuve d'écran (Playwright), contre la pile. My account, jeton utilisateur : « Generate user token », mot de
// passe confirmé dans la fenêtre commune de la coquille (F-COQUILLE-007), codes montrés (8 et 44 caractères) et utilisables en
// Basic ; « Reset user token » en donne d'autres. Jetons actifs et royaume user-token (état de la démonstration).
import { request } from '@playwright/test';
import { api, connecter, expect, message, test, unique } from '../aide-ecrans';

/** Un rôle d'essai qui donne « mon jeton » (usertoken-current:read) en plus de demo-dev. */
async function roleJeton(ctx: Awaited<ReturnType<typeof api>>) {
  const id = unique('rj');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id, name: id, description: 'Preuve', source: 'local', privileges: ['hangar-usertoken-current-read'], roles: ['demo-dev'] } })).status()).toBe(201);
  return id;
}


async function confirmer(page: import('@playwright/test').Page, mdp: string) {
  const c = page.getByRole('dialog', { name: 'Confirm your password' });
  await c.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await c.getByRole('button', { name: 'Confirm' }).click();
  await expect(c).toHaveCount(0);
}

test('My account : générer, voir et renouveler son jeton', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const role = await roleJeton(ctx);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role'] } })).status()).toBe(200);
  const id = unique('e54');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Ecran', email: 'essai@example.org', status: 'active',
    password: 'preuve-ecran-54', roles: [role] } })).status()).toBe(201);
  await new Promise((ok) => setTimeout(ok, 5500));

  await connecter(page, id, 'preuve-ecran-54', '/account');
  await expect(page.getByRole('heading', { name: 'User token' })).toBeVisible();
  await page.getByRole('button', { name: 'Generate user token' }).click();
  await confirmer(page, 'preuve-ecran-54');
  const d = page.getByRole('dialog', { name: 'Your user token' });
  await expect(d).toBeVisible();
  const codes = d.locator('dd');
  const nom = (await codes.nth(0).textContent())!.trim();
  const passe = (await codes.nth(1).textContent())!.trim();
  expect(nom).toHaveLength(8);
  expect(passe).toHaveLength(44);
  await d.getByRole('button', { name: 'Done' }).click();
  await expect(d).toHaveCount(0);
  await expect(page.getByText(/Valid until/)).toBeVisible();

  const basic = (n: string, p: string) => request.newContext({ baseURL: process.env['BASE_URL'],
    extraHTTPHeaders: { Authorization: `Basic ${Buffer.from(`${n}:${p}`).toString('base64')}` } });
  const avec = await basic(nom, passe);
  expect((await (await avec.get('/api/v1/security/account')).json()).userId).toBe(id);

  await page.getByRole('button', { name: 'Reset user token' }).click();
  await confirmer(page, 'preuve-ecran-54');
  await expect(page.locator('hds-alert').filter({ hasText: 'User token reset' }).first()).toBeVisible();
  const nouveau = (await d.locator('dd').nth(1).textContent())!.trim();
  expect(nouveau).not.toBe(passe);
  expect((await avec.get('/api/v1/security/account')).status()).toBe(401);
  await avec.dispose();
  await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
  await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
