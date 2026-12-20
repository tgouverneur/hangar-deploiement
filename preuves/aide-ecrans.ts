import { APIRequestContext, Page, expect, request, test as base } from '@playwright/test';

/**
 * Aides des preuves d'écran. Identifiants : HANGAR_UTILISATEUR / HANGAR_MOT_DE_PASSE (le compte de démonstration, .env) ;
 * comptes de la démonstration (outils/demo/scenario.json) : alice (demo-dev), bob (demo-ops).
 * Toute erreur de la console ou de la page fait échouer la preuve (sauf les refus attendus : 400, 401, 403, 404, 409, 501).
 */
export const UTILISATEUR = process.env['HANGAR_UTILISATEUR'] ?? 'admin';
export const MOT_DE_PASSE = process.env['HANGAR_MOT_DE_PASSE'] ?? '';

export const test = base.extend<{ erreurs: string[] }>({
  erreurs: [
    async ({ page }, use) => {
      const liste: string[] = [];
      page.on('pageerror', (e) => liste.push(e.message));
      page.on('console', (m) => m.type() === 'error' && !/status of (400|401|403|404|409|501)/.test(m.text()) && liste.push(m.text()));
      await use(liste);
      expect(liste).toEqual([]);
    },
    { auto: true },
  ],
});
export { expect };

/** Ouvre la page de connexion (avec retour à `retour`) et se connecte. */
export async function connecter(page: Page, qui = UTILISATEUR, mdp = MOT_DE_PASSE, retour?: string) {
  await page.goto(retour ? `/signin?returnTo=${encodeURIComponent(retour)}` : '/signin');
  await page.getByLabel('Username').fill(qui);
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByRole('banner').getByRole('link', { name: `My account: ${qui}` })).toBeVisible();
}

/** Message de la page (succès, information) : l'alerte en tête, pas les indicateurs de chargement. */
export function message(page: Page) {
  return page.locator('hds-alert[role=status]');
}

/** L'API, connectée en administrateur, pour préparer ou relire une donnée. */
export async function api(): Promise<APIRequestContext & { xsrf: Record<string, string> }> {
  const ctx = await request.newContext({ baseURL: process.env['BASE_URL'] });
  await ctx.get('/api/v1/session');
  expect((await ctx.post('/api/v1/session', { data: { username: UTILISATEUR, password: MOT_DE_PASSE } })).status()).toBe(200);
  const c = (await ctx.storageState()).cookies.find((k) => k.name === 'XSRF-TOKEN');
  return Object.assign(ctx, { xsrf: { 'X-XSRF-TOKEN': c?.value ?? '' } });
}

/** Un identifiant unique pour les données créées par une preuve. */
export function unique(prefixe: string) {
  return `${prefixe}-${Date.now().toString(36)}${Math.floor(Math.random() * 1e4)}`;
}

/** Accès invité actif ou non, puis 5 s pour que toutes les instances le voient (D-009). */
export async function invite(actif: boolean) {
  const ctx = await api();
  const r = await ctx.put('/api/v1/security/anonymous', {
    headers: ctx.xsrf, data: { enabled: actif, userId: 'anonymous', realm: 'local-authenticating' },
  });
  expect(r.status()).toBe(200);
  await ctx.dispose();
  await new Promise((ok) => setTimeout(ok, 5000));
}
