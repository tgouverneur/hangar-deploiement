// F-COQUILLE-051 : « Connect a client » (RG-COQUILLE-102 ; C52) : fenêtre « Find the address of a repository » en deux étapes
// (choisir un dépôt, copier son adresse) ; la fermer (« Done ») retire l'action de l'accueil pour ce navigateur, même après
// rechargement ; un autre navigateur la propose toujours.
import { connecter, expect, test } from '../aide-ecrans';

test('Connect a client : deux étapes, puis l’action disparaît pour ce navigateur', async ({ page, browser }) => {
  await connecter(page, 'alice', 'demo-alice-2026');
  await page.evaluate(() => localStorage.removeItem('hangar.connectDismissed'));
  await page.reload();
  const actions = page.getByRole('region', { name: 'Quick actions' });
  await actions.getByRole('button', { name: /Connect a client/ }).click();
  const fenetre = page.getByRole('dialog', { name: 'Find the address of a repository' });
  await expect(fenetre).toBeVisible();
  await expect(fenetre.getByText('1. Choose a repository')).toBeVisible();
  await expect(fenetre.getByText('2. Copy its address')).toBeVisible();
  await fenetre.getByRole('button', { name: 'Done' }).click();
  await expect(fenetre).toHaveCount(0);
  await expect(actions.getByRole('button', { name: /Connect a client/ })).toHaveCount(0);
  await page.reload();
  await expect(page.getByRole('region', { name: 'Quick actions' }).getByRole('link', { name: /Browse/ })).toBeVisible();
  await expect(page.getByRole('button', { name: /Connect a client/ })).toHaveCount(0);
  const autre = await browser.newContext({ baseURL: process.env['BASE_URL'] });
  const p2 = await autre.newPage();
  await connecter(p2, 'alice', 'demo-alice-2026');
  await expect(p2.getByRole('region', { name: 'Quick actions' }).getByRole('button', { name: /Connect a client/ })).toBeVisible();
  await autre.close();
});
