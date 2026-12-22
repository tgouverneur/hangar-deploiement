// preuve: seule (royaumes de la grappe changés puis remis)
// F-SECURITE-059 connexion OAuth 2.0 / OpenID Connect, F-SECURITE-058 (RG-SECURITE-120, 121 ; Q-SECURITE-004) : royaume
// oauth2 mis en usage ; dans un navigateur, la page de connexion de Hangar offre « Sign in with your organisation » ;
// Keycloak de la pile (ssouser, groupe hangar-sso-developers) ; retour sur la page demandée, connecté, sans être
// administrateur ; copie locale oauth2/ssouser avec son groupe comme rôle externe. My account › Sign out est l'adresse
// /oidc/logout : session de Hangar fermée, déconnexion chez Keycloak, retour à Hangar ; une nouvelle connexion redemande le
// mot de passe à Keycloak. Royaumes d'avant remis, copie locale supprimée.
import { api, expect, test } from '../aide-ecrans';
import { HANGAR_LOCAL, SSO_MOT_DE_PASSE, connexionKeycloak, remettreRoyaumes, royaumeSso } from '../aide-sso';

test('Connexion OAuth 2.0 / OIDC par Keycloak, puis déconnexion chez le fournisseur', async ({ page }) => {
  test.setTimeout(120_000);
  const ctx = await api();
  const avant = await royaumeSso(ctx, 'oauth2');
  try {
    const options = await (await page.request.get(`${HANGAR_LOCAL}/api/v1/security/sign-in-options`)).json();
    expect(options.singleSignOn).toMatchObject({ realm: 'oauth2' });

    await connexionKeycloak(page, 'ssouser');
    const session = await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json();
    expect(session).toMatchObject({ authenticated: true, userId: 'ssouser', administrator: false, signOutUrl: '/oidc/logout' });
    expect(session.privileges).not.toContain('*');

    const copie = await ctx.get('/api/v1/security/users/oauth2/ssouser');
    expect(copie.status()).toBe(200);
    expect(await copie.json()).toMatchObject({ source: 'oauth2', userId: 'ssouser' });
    expect((await copie.json()).externalRoles).toContain('hangar-sso-developers');

    // Déconnexion : un lien vers /oidc/logout, qui passe par Keycloak et revient à Hangar.
    await page.getByRole('banner').getByRole('link', { name: 'My account: ssouser' }).click();
    const sortie = page.getByRole('link', { name: 'Sign out' });
    await expect(sortie).toHaveAttribute('href', '/oidc/logout');
    const versKeycloak = page.waitForRequest((r) => /\/protocol\/openid-connect\/logout\?.*id_token_hint=/.test(r.url()));
    await sortie.click();
    await versKeycloak;
    await page.waitForURL((u) => u.href.startsWith(HANGAR_LOCAL) && !u.pathname.startsWith('/oidc/'), { timeout: 30_000 });
    expect((await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json()).authenticated).toBe(false);

    // La session chez Keycloak est fermée aussi : Keycloak redemande l'identifiant et le mot de passe.
    await page.goto(`${HANGAR_LOCAL}/signin`);
    await page.getByRole('link', { name: 'Sign in with your organisation' }).click();
    await expect(page.locator('#password')).toBeVisible({ timeout: 20_000 });
  } finally {
    await remettreRoyaumes(ctx, avant);
    await ctx.delete('/api/v1/security/users/oauth2/ssouser', { headers: ctx.xsrf });
    await ctx.dispose();
  }
});

// Q-SECURITE-004, RG-SECURITE-120 : revendication à égalité exacte (email = ssouser@example.org) : ssouser se connecte ;
// ssoeve est refusée par une page du serveur « Sign-in not completed », sans session. Réglages OAuth 2.0 d'avant remis.
test('OIDC : revendications à égalité exacte', async ({ browser }) => {
  test.setTimeout(150_000);
  const ctx = await api();
  const reglages = await (await ctx.get('/api/v1/security/oauth2')).json();
  const { clientSecretSet: _ignore, ...corps } = reglages;
  const r = await ctx.put('/api/v1/security/oauth2', {
    headers: ctx.xsrf, data: { ...corps, clientSecret: null, exactMatchClaims: { email: 'ssouser@example.org' } } });
  expect(r.status(), await r.text()).toBe(200);
  const avant = await royaumeSso(ctx, 'oauth2');
  try {
    const admis = await browser.newContext();
    await connexionKeycloak(await admis.newPage(), 'ssouser');
    await admis.close();

    const refuse = await browser.newContext();
    const page = await refuse.newPage();
    await page.goto(`${HANGAR_LOCAL}/signin`);
    await page.getByRole('link', { name: 'Sign in with your organisation' }).click();
    await page.locator('#username').fill('ssoeve');
    await page.locator('#password').fill(SSO_MOT_DE_PASSE);
    await page.locator('#kc-login').click();
    await expect(page.getByRole('heading', { name: 'Sign-in not completed' })).toBeVisible({ timeout: 30_000 });
    await expect(page.getByText('Your account is not allowed to sign in to Hangar.')).toBeVisible();
    expect((await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json()).authenticated).toBe(false);
    await refuse.close();
  } finally {
    await ctx.put('/api/v1/security/oauth2', { headers: ctx.xsrf, data: { ...corps, clientSecret: null } });
    await remettreRoyaumes(ctx, avant);
    for (const qui of ['ssoeve', 'ssouser']) await ctx.delete(`/api/v1/security/users/oauth2/${qui}`, { headers: ctx.xsrf });
    await ctx.dispose();
  }
});
