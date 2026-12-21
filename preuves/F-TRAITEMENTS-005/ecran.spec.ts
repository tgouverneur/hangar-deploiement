// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-005 : preuve d'écran (onglet Settings, Save), même parcours que F-TRAITEMENTS-004 : liste, choix du type, création, résumé, Start now, réglages, suppression.
// résumé (002), « Start now » (009), réglages enregistrés (005), suppression (008).
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Tâches : créer une tâche de stockage, la lancer, la modifier, la supprimer', async ({ page }) => {
  test.setTimeout(60_000);
  const nom = unique('preuve-tache');
  await connecter(page);
  await page.goto('/operations/tasks');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Scheduled tasks');
  await expect(page.getByRole('link', { name: 'Manual demo' })).toBeVisible();

  await page.getByRole('link', { name: 'New task' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Choose a task kind');
  await page.getByRole('link', { name: 'Storage - delete temporary files' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('New task: Storage - delete temporary files');
  await page.getByLabel('Name of the task').fill(nom);
  await page.getByRole('combobox', { name: 'Storage', exact: true }).selectOption('default');
  // Réglages uniques : deux tâches du même type aux mêmes réglages sont refusées (RG d'origine).
  await page.getByLabel('Older than (days)').fill(String(100 + Math.floor(Math.random() * 9000)));
  await page.getByRole('button', { name: 'Create' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('has been created.');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(nom);

  await page.getByRole('button', { name: 'Start now' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Start now' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('has been started.');
  // Comme l'origine, la fiche ne se relit pas d'elle-même après « Start now » : « Reload data » de l'en-tête la relit.
  await expect(async () => {
    await page.getByRole('button', { name: 'Reload data' }).click();
    await expect(page.getByText('Succeeded', { exact: false })).toBeVisible({ timeout: 1000 });
  }).toPass({ timeout: 20_000 });
  await expect(page.getByRole('button', { name: 'Start now' })).toBeEnabled();

  await page.getByRole('tab', { name: 'Settings' }).click();
  await expect(page.getByLabel('Name of the task')).toHaveValue(nom);
  await page.getByLabel('Name of the task').fill(`${nom}-b`);
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('has been saved.');

  const ctx = await api();
  const lu = await (await ctx.get(`/api/v1/tasks?q=${nom}-b`)).json();
  expect(lu.items[0].name).toBe(`${nom}-b`);
  expect(lu.items[0].lastRun.outcome).toBe('succeeded');

  await page.getByRole('button', { name: 'Remove task' }).click();
  await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).click();
  await expect(page).toHaveURL(/\/operations\/tasks$/);
  await expect(page.locator('hds-alert.app-notice')).toContainText('has been removed.');
  await expect(page.getByRole('link', { name: `${nom}-b` })).toHaveCount(0);
  expect((await (await ctx.get(`/api/v1/tasks?q=${nom}`)).json()).items).toEqual([]);
  await ctx.dispose();
});
