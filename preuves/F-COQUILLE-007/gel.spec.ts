// preuve: seule (état commun de la pile : gel de la grappe en lecture seule, réglages des jetons utilisateur et royaumes)
// F-COQUILLE-007, cas C68 (RG-COQUILLE-014, RG-COQUILLE-015 ; Q-STOCKAGE-009, RG-STOCKAGE-112, E-STOCKAGE-017) : grappe gelée,
// My account > « Generate user token », bon mot de passe dans « Confirm your password » : la fenêtre affiche « The server
// is in read-only mode; changes are refused for now. » (503 server.read-only), reste ouverte avec le nom prérempli, aucun
// jeton n'est montré, la session reste ouverte. Après la levée du gel, le même geste rend le jeton. Le refus côté serveur,
// sur les deux instances, est prouvé par gel.hurl. Les seuls messages de console admis en plus des refus ordinaires sont
// les 503.
import { test as base } from '@playwright/test';
import { api, connecter, expect, unique } from '../aide-ecrans';

const test = base.extend<{ erreurs: string[] }>({
  erreurs: [
    async ({ page }, use) => {
      const liste: string[] = [];
      page.on('pageerror', (e) => liste.push(e.message));
      page.on('console', (m) => m.type() === 'error' && !/status of (400|401|403|404|409|501|503)/.test(m.text()) && liste.push(m.text()));
      await use(liste);
      expect(liste).toEqual([]);
    },
    { auto: true },
  ],
});

const GEL = 'The server is in read-only mode; changes are refused for now.';
const pause = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

test('Confirm your password pendant le gel : refus affiché, fenêtre ouverte, puis jeton après la levée', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const role = unique('r07g');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: role, name: role, description: 'Preuve', source: 'local', privileges: ['hangar-usertoken-current-read'], roles: ['demo-dev'] } })).status()).toBe(201);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'ldap', 'user-token', 'default-role'] } })).status()).toBe(200);
  const id = unique('e07g');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Gel', email: 'essai@example.org', status: 'active',
    password: 'preuve-gel-07', roles: [role] } })).status()).toBe(201);
  let gele = false;
  try {
    await pause(5500);
    await connecter(page, id, 'preuve-gel-07', '/account');
    const generer = page.getByRole('button', { name: 'Generate user token' });
    await expect(generer).toBeVisible();

    expect((await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: 'preuve F-COQUILLE-007 (C68, écran)' } })).status()).toBe(200);
    gele = true;
    await pause(5500); // vu par les deux instances en 5 s au plus (D-009)

    await generer.click();
    const c = page.getByRole('dialog', { name: 'Confirm your password' });
    await expect(c).toBeVisible();
    await c.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-gel-07');
    await c.getByRole('button', { name: 'Confirm' }).click();
    await expect(c.getByText(GEL)).toBeVisible();
    await expect(c).toBeVisible();
    await expect(c.getByRole('textbox', { name: 'Username' })).toHaveValue(id);
    await expect(page.getByRole('dialog', { name: 'Your user token' })).toHaveCount(0);
    expect((await (await page.request.get('/api/v1/session')).json()).authenticated).toBe(true);
    // Au clavier : le refus se répète tant que la grappe est gelée.
    await c.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-gel-07');
    await c.getByRole('textbox', { name: 'Password', exact: true }).press('Enter');
    await expect(c.getByText(GEL)).toBeVisible();
    await expect(page.getByRole('dialog', { name: 'Your user token' })).toHaveCount(0);

    expect((await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf })).status()).toBe(200);
    gele = false;
    await pause(5500);

    await c.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-gel-07');
    await c.getByRole('button', { name: 'Confirm' }).click();
    await expect(c).toHaveCount(0);
    await expect(page.getByRole('dialog', { name: 'Your user token' })).toBeVisible();
  } finally {
    if (gele) await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf });
    await pause(5500);
    await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
    await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
    await ctx.dispose();
  }
});
