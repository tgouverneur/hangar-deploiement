// F-COQUILLE-036 : indicateur des contrôles d'état (RG-COQUILLE-060, RG-COQUILLE-062 ; C31, C32). L'administrateur voit
// « System health » ; son libellé suit la santé de la grappe lue par l'API (/health : une instance en défaut → « Health:
// attention needed », sinon « Health: all checks pass ») ; il mène à Status. L'état reçu forcé dans ce navigateur montre
// les deux libellés. alice, sans droit sur Status, n'a pas le bouton.
import { Page } from '@playwright/test';
import { api, connecter, expect, test } from '../aide-ecrans';

async function forcer(page: Page, echec: boolean) {
  await page.unroute('**/api/v1/ui/state**');
  await page.route('**/api/v1/ui/state**', async (r) => {
    const reponse = await r.fetch();
    const corps = await reponse.json();
    corps.values = { ...corps.values, healthChecksFailed: echec };
    corps.hashes = { ...corps.hashes, healthChecksFailed: `preuve-${echec}` };
    await r.fulfill({ response: reponse, json: corps });
  });
  await page.reload();
}

test('System health : libellé selon la santé, lien vers Status, absent sans droit', async ({ page }) => {
  const ctx = await api();
  const sante = await (await ctx.get('/api/v1/health')).json();
  await ctx.dispose();
  const enDefaut = (sante.items as { healthy: boolean }[]).some((i) => !i.healthy);
  await connecter(page);
  const tete = page.getByRole('banner');
  const attendu = enDefaut ? 'Health: attention needed' : 'Health: all checks pass';
  await expect(tete.getByRole('link', { name: attendu })).toBeVisible();
  await tete.getByRole('link', { name: attendu }).click();
  await expect(page).toHaveURL(/\/operations\/status/);
  await forcer(page, true);
  await expect(page.getByRole('banner').getByRole('link', { name: 'Health: attention needed' })).toBeVisible();
  await forcer(page, false);
  await expect(page.getByRole('banner').getByRole('link', { name: 'Health: all checks pass' })).toBeVisible();
  await page.unroute('**/api/v1/ui/state**');
  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(page.getByRole('banner').getByRole('link', { name: /^Health:/ })).toHaveCount(0);
});
