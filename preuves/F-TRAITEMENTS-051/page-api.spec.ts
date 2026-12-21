// F-TRAITEMENTS-051 : page « API » (Operations > Server settings > API ; RG-TRAITEMENTS-073, cas T55 et T56). Titre et
// description de Hangar, version de la description publiée ; « Find an operation » : « task » ne laisse que les opérations
// qui le contiennent (sans tenir compte de la casse), « Showing operations that contain "task" », « Reset » rend tout ;
// « Try it » envoie la requête avec la session (200). Sans la lecture des réglages (alice, rôle demo-dev) : page refusée.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Page API : chercher une opération, l’essayer ; refusée sans droit', async ({ page, browser }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const version = (await (await ctx.get('/api/v1/openapi.json')).json()).info.version as string;
  await ctx.dispose();

  await connecter(page);
  await page.goto('/settings/api');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('API');
  await expect(page.getByText('Learn how to use Hangar from scripts and tools.')).toBeVisible();
  await expect(page.getByText(`Hangar API, version ${version}`)).toBeVisible();
  const operations = page.locator('details.api-op > summary');
  await expect(operations.first()).toBeVisible();
  const toutes = await operations.count();
  await expect(operations.filter({ hasText: '/session' }).first()).toBeVisible();

  await page.getByLabel('Find an operation').fill('TASK');
  await expect(page.getByRole('status').filter({ hasText: 'Showing operations that contain "TASK"' })).toBeVisible();
  const restantes = await operations.count();
  expect(restantes).toBeGreaterThan(0);
  expect(restantes).toBeLessThan(toutes);
  await expect(operations.filter({ hasText: '/tasks/{id}/stop' })).toHaveCount(1);
  await expect(operations.filter({ hasText: '/session' })).toHaveCount(0);

  // Essayer « GET /task-kinds » : réponse 200 avec les types de tâches.
  const op = page.locator('details.api-op').filter({ has: page.locator('summary .api-path', { hasText: /\/task-kinds$/ }) }).first();
  await op.locator(':scope > summary').click();
  await op.getByRole('button', { name: 'Send' }).click();
  await expect(op.getByRole('status')).toHaveText('Status 200');
  await expect(op.locator('pre')).toContainText('repository.move');

  await page.getByRole('button', { name: 'Reset' }).click();
  await expect(page.getByLabel('Find an operation')).toHaveValue('');
  await expect(operations).toHaveCount(toutes);

  // Sans la lecture des réglages : l'entrée de menu n'est pas offerte et l'adresse est refusée.
  const autre = await browser.newPage();
  await connecter(autre, 'alice', 'demo-alice-2026');
  await autre.goto('/settings/api');
  await expect(autre.getByRole('heading', { level: 1 })).toHaveText('You cannot open this page');
  await expect(autre.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'API', exact: true })).toHaveCount(0);
  await autre.close();
});
