// preuve: seule (état commun de la pile : réglages des jetons utilisateur et royaumes, comme F-SECURITE-054)
// F-COQUILLE-007 : fenêtre commune « Confirm your password » (RG-COQUILLE-014, RG-COQUILLE-015 ; C06, C08), ouverte par My
// account avant de générer un jeton (SECURITE) : nom prérempli en lecture seule, « Confirm » inactif tant que le mot de passe
// est vide ; « Cancel » abandonne l'opération (aucun jeton) ; un mauvais mot de passe → « Password not accepted. », la
// fenêtre reste et la session aussi ; le bon → la fenêtre se ferme et l'opération a lieu.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Confirm your password : annuler, refus, puis confirmation', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const role = unique('r07');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: role, name: role, description: 'Preuve', source: 'local', privileges: ['hangar-usertoken-current-read'], roles: ['demo-dev'] } })).status()).toBe(201);
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  expect((await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role'] } })).status()).toBe(200);
  const id = unique('e07');
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: id, firstName: 'Essai', lastName: 'Confirmation', email: 'essai@example.org', status: 'active',
    password: 'preuve-ecran-07', roles: [role] } })).status()).toBe(201);
  try {
    await new Promise((ok) => setTimeout(ok, 5500));
    await connecter(page, id, 'preuve-ecran-07', '/account');
    const generer = page.getByRole('button', { name: 'Generate user token' });
    await generer.click();
    const c = page.getByRole('dialog', { name: 'Confirm your password' });
    await expect(c).toBeVisible();
    await expect(c.getByRole('textbox', { name: 'Username' })).toHaveValue(id);
    await expect(c.getByRole('textbox', { name: 'Username' })).toHaveAttribute('readonly', /.*/);
    await expect(c.getByRole('button', { name: 'Confirm' })).toBeDisabled();
    await c.getByRole('button', { name: 'Cancel' }).first().click();
    await expect(c).toHaveCount(0);
    await expect(page.getByRole('dialog', { name: 'Your user token' })).toHaveCount(0);
    await generer.click();
    await c.getByRole('textbox', { name: 'Password', exact: true }).fill('pas-le-bon');
    await c.getByRole('button', { name: 'Confirm' }).click();
    await expect(c.getByText('Password not accepted.')).toBeVisible();
    await expect(c).toBeVisible();
    expect((await (await page.request.get('/api/v1/session')).json()).authenticated).toBe(true);
    await c.getByRole('textbox', { name: 'Password', exact: true }).fill('preuve-ecran-07');
    await c.getByRole('button', { name: 'Confirm' }).click();
    await expect(c).toHaveCount(0);
    await expect(page.getByRole('dialog', { name: 'Your user token' })).toBeVisible();
  } finally {
    await ctx.delete(`/api/v1/security/users/local/${id}`, { headers: ctx.xsrf });
    await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
    await ctx.dispose();
  }
});
