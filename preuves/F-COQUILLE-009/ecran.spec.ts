// F-COQUILLE-009 : nouvelle version déployée (RG-COQUILLE-021, C13, C14). La réponse de l'état de l'écran porte un autre
// identifiant de déploiement (comme après la mise à jour de Hangar) : « Hangar was updated », « The page will reload to use the
// new version. » ; « Reload now » recharge la page. Sans changement d'identifiant (une instance qui redémarre garde le
// sien, vérifié par l'API sur les deux instances), aucune fenêtre.
import { connecter, expect, test } from '../aide-ecrans';

test('Nouvelle version : « Hangar was updated », puis rechargement', async ({ page, request }) => {
  test.setTimeout(60_000);
  // Même identifiant de déploiement, quelle que soit l'instance qui répond (C14).
  const ids = new Set<string>();
  for (let i = 0; i < 8; i++) ids.add((await (await request.get('/api/v1/ui/state')).json()).deploymentId);
  expect(ids.size).toBe(1);
  await connecter(page);
  await page.waitForTimeout(6_000);
  const fenetre = page.getByRole('dialog', { name: 'Hangar was updated' });
  await expect(fenetre).toHaveCount(0);
  await page.route('**/api/v1/ui/state**', async (r) => {
    const reponse = await r.fetch();
    const corps = await reponse.json();
    await r.fulfill({ response: reponse, json: { ...corps, deploymentId: `${corps.deploymentId}-nouvelle` } });
  });
  await expect(fenetre).toBeVisible({ timeout: 15_000 });
  await expect(fenetre.getByText('The page will reload to use the new version.')).toBeVisible();
  await page.unroute('**/api/v1/ui/state**');
  const recharge = page.waitForEvent('load');
  await fenetre.getByRole('button', { name: 'Reload now' }).click();
  await recharge;
  await expect(page.getByRole('heading', { name: 'Welcome to Hangar' })).toBeVisible();
  await expect(fenetre).toHaveCount(0);
});
