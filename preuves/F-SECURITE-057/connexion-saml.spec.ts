// preuve: seule (royaumes de la grappe changés puis remis)
// F-SECURITE-057 connexion SAML, F-SECURITE-056 (RG-SECURITE-119, 121 ; Q-SECURITE-003) : réglages SAML de la démonstration
// relus et réenregistrés, métadonnées du fournisseur rechargées chez Keycloak (200) ; royaume saml mis en usage ; dans un navigateur, « Sign in with your
// organisation » mène à Keycloak (ssouser, groupe hangar-sso-developers), dont la réponse SAML revient à /saml : connecté sur
// la page demandée, sans être administrateur, sans adresse de déconnexion chez le fournisseur ; copie locale saml/ssouser
// avec son groupe comme rôle externe (son rôle de correspondance donne demo-deploy). Sign out ferme la session de Hangar.
// Royaumes d'avant remis, copie locale supprimée.
import { api, expect, test } from '../aide-ecrans';
import { HANGAR_LOCAL, connexionKeycloak, reglagesSamlAJour, remettreRoyaumes, royaumeSso } from '../aide-sso';

test('Connexion SAML par Keycloak', async ({ page }) => {
  test.setTimeout(120_000);
  const ctx = await api();
  const reglages = await reglagesSamlAJour(ctx);
  const r = await ctx.put('/api/v1/security/saml', { headers: ctx.xsrf, data: reglages });
  expect(r.status(), await r.text()).toBe(200);
  expect(await r.json()).toMatchObject({ entityId: 'urn:hangar:saml', usernameAttribute: 'username' });

  const avant = await royaumeSso(ctx, 'saml');
  try {
    const options = await (await page.request.get(`${HANGAR_LOCAL}/api/v1/security/sign-in-options`)).json();
    expect(options.singleSignOn).toMatchObject({ realm: 'saml' });

    await connexionKeycloak(page, 'ssouser');
    const session = await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json();
    expect(session).toMatchObject({ authenticated: true, userId: 'ssouser', administrator: false });
    expect(session.signOutUrl ?? null).toBeNull();
    expect(session.privileges).not.toContain('*');

    const copie = await ctx.get('/api/v1/security/users/saml/ssouser');
    expect(copie.status()).toBe(200);
    const fiche = await copie.json();
    expect(fiche).toMatchObject({ source: 'saml', userId: 'ssouser', email: 'ssouser@example.org' });
    expect(fiche.externalRoles).toContain('hangar-sso-developers');

    await page.getByRole('banner').getByRole('link', { name: 'My account: ssouser' }).click();
    await page.getByRole('button', { name: 'Sign out' }).click();
    await page.waitForURL((u) => u.href.startsWith(HANGAR_LOCAL) && u.pathname !== '/account');
    expect((await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json()).authenticated).toBe(false);
  } finally {
    await remettreRoyaumes(ctx, avant);
    await ctx.delete('/api/v1/security/users/saml/ssouser', { headers: ctx.xsrf });
    await ctx.dispose();
  }
});

// Q-SECURITE-003, RG-SECURITE-121 : rôle par défaut de SAML (demo-dev) : ssoeve, dont le groupe hangar-sso-operators n'est
// l'identifiant d'aucun rôle de Hangar, le reçoit (ses privilèges, pas un rôle externe de sa fiche) ; ssouser, dont le groupe hangar-sso-developers est un rôle, ne le reçoit
// pas. Réglages SAML d'avant remis.
test('SAML : rôle par défaut quand aucun groupe ne correspond', async ({ browser }) => {
  test.setTimeout(150_000);
  const ctx = await api();
  const reglages = await reglagesSamlAJour(ctx);
  const r = await ctx.put('/api/v1/security/saml', { headers: ctx.xsrf, data: { ...reglages, defaultRole: 'demo-dev' } });
  expect(r.status(), await r.text()).toBe(200);
  const avant = await royaumeSso(ctx, 'saml');
  try {
    for (const [qui, attendu] of [['ssoeve', true], ['ssouser', false]] as const) {
      const contexte = await browser.newContext();
      const page = await contexte.newPage();
      await connexionKeycloak(page, qui);
      const s = await (await page.request.get(`${HANGAR_LOCAL}/api/v1/session`)).json();
      expect(s.privileges.includes('deploy:read'), `${qui} : deploy:read`).toBe(true);
      // repository-view:*:*:browse ne vient que de demo-dev (qui contient hangar-anonymous) : le rôle par défaut.
      expect(s.privileges.includes('repository-view:*:*:browse'), `${qui} : rôle par défaut demo-dev`).toBe(attendu);
      await contexte.close();
    }
  } finally {
    await ctx.put('/api/v1/security/saml', { headers: ctx.xsrf, data: reglages });
    await remettreRoyaumes(ctx, avant);
    for (const qui of ['ssoeve', 'ssouser']) await ctx.delete(`/api/v1/security/users/saml/${qui}`, { headers: ctx.xsrf });
    await ctx.dispose();
  }
});
