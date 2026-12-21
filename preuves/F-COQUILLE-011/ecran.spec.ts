// F-COQUILLE-011 : fin de session après inactivité (RG-COQUILLE-023, RG-COQUILLE-025 ; C15). Délai réglé à 1 min pour ce
// navigateur (aide-coquille.ts) : 30 s avant la fin, « Still there? » et « Signing you out in <n> s » ; « Stay signed in »
// garde la session ; sans activité ensuite, déconnexion : « You were signed out after a period of inactivity. », « Sign in
// again » et « Done », message « Signed out after 1 minutes without activity » ; la session est fermée côté serveur.
import { connecter, expect, test } from '../aide-ecrans';
import { reglagesEcran } from '../aide-coquille';

test('Inactivité : avertissement, « Stay signed in », puis déconnexion', async ({ page }) => {
  test.setTimeout(180_000);
  await reglagesEcran(page, { inactivityTimeout: 1 });
  await connecter(page);
  const fenetre = page.getByRole('dialog', { name: 'Still there?' });
  await expect(fenetre).toBeVisible({ timeout: 45_000 });
  await expect(fenetre.getByText(/Signing you out in \d+ s/)).toBeVisible();
  await fenetre.getByRole('button', { name: 'Stay signed in' }).click();
  await expect(fenetre).toHaveCount(0);
  expect((await (await page.request.get('/api/v1/session')).json()).authenticated).toBe(true);
  await expect(fenetre).toBeVisible({ timeout: 45_000 });
  await expect(fenetre.getByText('You were signed out after a period of inactivity.')).toBeVisible({ timeout: 45_000 });
  await expect(fenetre.getByRole('button', { name: 'Sign in again' })).toBeVisible();
  await expect(page.locator('hds-alert').filter({ hasText: 'Signed out after 1 minutes without activity' }).first()).toBeVisible();
  expect((await (await page.request.get('/api/v1/session')).json()).authenticated).toBe(false);
  await fenetre.getByRole('button', { name: 'Done' }).click();
  await expect(fenetre).toHaveCount(0);
});
