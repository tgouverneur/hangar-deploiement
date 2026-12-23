import { APIRequestContext, Page, expect } from '@playwright/test';

/**
 * Aides des preuves de connexion unique (F-SECURITE-057, F-SECURITE-059 ; Keycloak de la pile, royaume « hangar » importé,
 * réglages SAML et OAuth 2.0 posés par [demo]). Le navigateur doit ouvrir Hangar sur http://localhost:<port> (et non
 * 127.0.0.1) : ce sont les adresses de retour que le royaume importé permet (keycloak/hangar-realm.json). Keycloak est
 * joint à l'adresse que Hangar donne (localhost:HANGAR_PORT_KEYCLOAK). Mot de passe des utilisateurs fictifs de Keycloak :
 * HANGAR_SSO_MOT_DE_PASSE (outils/rejouer-preuves.sh, depuis HANGAR_DEMO_SSO_MOT_DE_PASSE de .env).
 */
export const HANGAR_LOCAL = (process.env['BASE_URL'] ?? 'http://127.0.0.1:8080').replace('://127.0.0.1', '://localhost');
export const SSO_MOT_DE_PASSE = process.env['HANGAR_SSO_MOT_DE_PASSE'] ?? '';

/**
 * Réglages SAML de Hangar, avec les métadonnées du fournisseur relues chez Keycloak (descripteur du royaume, à l'adresse que
 * donnent les métadonnées enregistrées) : un Keycloak recréé tire de nouvelles clés de signature, et les métadonnées posées
 * par [demo] ne valent plus (réponse SAML refusée, connexion qui reste sur /saml). C'est ce qu'un administrateur ferait :
 * recharger les métadonnées du fournisseur. Rien d'autre n'est changé.
 */
export async function reglagesSamlAJour(ctx: APIRequestContext) {
  const reglages = await (await ctx.get('/api/v1/security/saml')).json();
  const m = String(reglages.idpMetadata ?? '').match(/Location="(https?:\/\/[^"]+\/realms\/[^/"]+\/protocol\/saml)"/);
  expect(m, 'adresse SAML de Keycloak dans les métadonnées enregistrées').not.toBeNull();
  const r = await ctx.get(`${m![1]}/descriptor`);
  expect(r.status(), 'descripteur SAML de Keycloak').toBe(200);
  return { ...reglages, idpMetadata: await r.text() };
}

/** Met en usage le seul royaume de connexion unique `sso` (après le royaume local) ; rend les royaumes d'avant. */
export async function royaumeSso(ctx: APIRequestContext & { xsrf: Record<string, string> }, sso: 'saml' | 'oauth2') {
  const avant: string[] = (await (await ctx.get('/api/v1/security/realms')).json()).active;
  const autres = avant.filter((r) => r !== 'saml' && r !== 'oauth2');
  const i = Math.max(autres.indexOf('local-authenticating'), 0) + 1;
  const actifs = [...autres.slice(0, i), sso, ...autres.slice(i)];
  const r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: actifs } });
  expect(r.status(), await r.text()).toBe(200);
  await new Promise((ok) => setTimeout(ok, 6000)); // vu par toutes les instances en 5 s (X-002, D-009)
  return avant;
}

export async function remettreRoyaumes(ctx: APIRequestContext & { xsrf: Record<string, string> }, avant: string[]) {
  const r = await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: avant } });
  expect(r.status(), await r.text()).toBe(200);
  await new Promise((ok) => setTimeout(ok, 6000));
}

/** Depuis la page de connexion de Hangar : « Sign in with your organisation », puis la page de connexion de Keycloak. */
export async function connexionKeycloak(page: Page, qui: string) {
  expect(SSO_MOT_DE_PASSE, 'HANGAR_SSO_MOT_DE_PASSE').not.toBe('');
  await page.goto(`${HANGAR_LOCAL}/signin?returnTo=${encodeURIComponent('/browse')}`);
  await page.getByRole('link', { name: 'Sign in with your organisation' }).click();
  await expect(page).toHaveURL(/\/realms\/hangar\/protocol\//, { timeout: 20_000 });
  await page.locator('#username').fill(qui);
  await page.locator('#password').fill(SSO_MOT_DE_PASSE);
  await page.locator('#kc-login').click();
  await expect(page).toHaveURL(`${HANGAR_LOCAL}/browse`, { timeout: 30_000 });
  await expect(page.getByRole('banner').getByRole('link', { name: `My account: ${qui}` })).toBeVisible();
}
