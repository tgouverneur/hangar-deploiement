// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-053 : preuve d'écran (Playwright), contre la pile. User tokens : « Reset every user token » exige le texte exact
// (« Reset all tokens ») ; texte faux : refus sous le champ, rien supprimé ; texte exact : « All user tokens reset » et le jeton
// existant de l'administrateur disparaît.
import { api, connecter, expect, message, test, MOT_DE_PASSE, UTILISATEUR } from '../aide-ecrans';

test('User tokens : réinitialiser tous les jetons, texte à taper', async ({ page }) => {
  const ctx = await api();
  expect((await ctx.put('/api/v1/security/user-tokens/settings', { headers: ctx.xsrf, data: {
    enabled: true, protectRepositories: false, expirationEnabled: true, expirationDays: 90 } })).status()).toBe(200);
  const t = await ctx.post('/api/v1/ui/password-confirmations', { headers: ctx.xsrf, data: { username: UTILISATEUR, password: MOT_DE_PASSE } });
  expect([200, 201]).toContain((await ctx.post('/api/v1/security/account/token/reveal', { headers: ctx.xsrf,
    data: { ticket: (await t.json()).ticket } })).status());
  expect((await (await ctx.get('/api/v1/security/account/token')).json()).exists).toBe(true);

  await connecter(page, undefined, undefined, '/access/user-tokens');
  await page.getByRole('button', { name: 'Reset every user token' }).click();
  const d = page.getByRole('alertdialog', { name: 'Reset every user token?' });
  await d.getByLabel('Type “Reset all tokens” to confirm').fill('reset all');
  await d.getByRole('button', { name: 'Reset every user token' }).click();
  await expect(d).toContainText('Type the confirmation text exactly');
  expect((await (await ctx.get('/api/v1/security/account/token')).json()).exists).toBe(true);
  await d.getByLabel('Type “Reset all tokens” to confirm').fill('Reset all tokens');
  await d.getByRole('button', { name: 'Reset every user token' }).click();
  await expect(d).toHaveCount(0);
  await expect(message(page)).toContainText('All user tokens reset');
  expect((await (await ctx.get('/api/v1/security/account/token')).json()).exists).toBe(false);
  await ctx.dispose();
});
