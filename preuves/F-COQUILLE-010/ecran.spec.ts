// F-COQUILLE-010 : perte et retour de la connexion au serveur (RG-COQUILLE-022, C12). Les lectures de l'état de l'écran
// (GET /ui/state) sont coupées dans le navigateur, comme un serveur injoignable : trois avertissements « Connection to the
// server lost », puis la fenêtre « Hangar cannot reach its server right now. » ; le réseau rendu, « Try again » →
// « Connection restored », fenêtre fermée.
import { connecter, expect, test } from '../aide-ecrans';

test('Serveur injoignable : avertissements, fenêtre, « Try again », « Connection restored »', async ({ page, erreurs }) => {
  test.setTimeout(90_000);
  await connecter(page);
  let coupe = true;
  await page.route('**/api/v1/ui/state**', (r) => (coupe ? r.abort('connectionrefused') : r.continue()));
  const fenetre = page.getByRole('dialog', { name: 'Connection to the server lost' })
    .or(page.getByRole('alertdialog', { name: 'Connection to the server lost' }));
  await expect(page.locator('hds-alert').filter({ hasText: 'Connection to the server lost' }).first()).toBeVisible({ timeout: 15_000 });
  await expect(fenetre).toBeVisible({ timeout: 30_000 });
  await expect(fenetre.getByText('Hangar cannot reach its server right now.')).toBeVisible();
  coupe = false;
  await fenetre.getByRole('button', { name: 'Try again' }).click();
  await expect(page.locator('hds-alert').filter({ hasText: 'Connection restored' }).first()).toBeVisible();
  await expect(fenetre).toHaveCount(0);
  // Les lectures coupées exprès s'écrivent dans la console du navigateur : seules celles-là sont permises.
  const autres = erreurs.filter((e) => !/ERR_CONNECTION_REFUSED/.test(e));
  erreurs.splice(0, erreurs.length, ...autres);
});
