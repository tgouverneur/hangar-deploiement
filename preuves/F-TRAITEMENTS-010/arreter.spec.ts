// preuve: seule (état commun de la pile : tâches : lancées, arrêtées, ordonnanceur ou phase des tâches)
// F-TRAITEMENTS-010 : arrêter une tâche à l'écran (« Stop », RG-TRAITEMENTS-031, RG-TRAITEMENTS-032, cas T27). Une tâche
// qui dure (déplacement d'un dépôt de 1 000 fichiers) est lancée par « Start now » ; « Stop » n'est offert que pendant
// l'exécution ; confirmation « Stop task …? », annulée une fois (la tâche continue), puis acceptée : « Task … has been asked
// to stop. » ; la tâche finit d'elle-même, dernier résultat « Stopped » , avant la fin du déplacement (moins de 14 s).
import { api, connecter, expect, test } from '../aide-ecrans';
import { attendreTache, deplacementLong, retirer } from '../aide-traitements';

test('Tâches : arrêter une tâche en cours depuis son écran', async ({ page }) => {
  test.setTimeout(240_000);
  const ctx = await api();
  const d = await deplacementLong(ctx);
  const affiche = `${d.nom} (Repository - change storage)`;
  await connecter(page);
  await page.goto(`/operations/tasks/${d.tache}`);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(d.nom);
  // En attente : « Stop » n'est pas offert.
  await expect(page.getByRole('button', { name: 'Stop', exact: true })).toBeDisabled();

  await page.getByRole('button', { name: 'Start now' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Start now' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText(`Task ${affiche} has been started.`);
  await expect(async () => {
    await page.getByRole('button', { name: 'Reload data' }).click();
    await expect(page.getByText('Running', { exact: false }).first()).toBeVisible({ timeout: 500 });
  }).toPass({ timeout: 10_000 });
  await expect(page.getByRole('button', { name: 'Stop', exact: true })).toBeEnabled();

  // Confirmation refusée : rien n'est demandé, la tâche tourne toujours.
  await page.getByRole('button', { name: 'Stop', exact: true }).click();
  const fenetre = page.getByRole('dialog');
  await expect(fenetre).toContainText(`Stop task ${affiche}?`);
  await expect(fenetre).toContainText('The task is asked to stop and stops at its own pace.');
  await fenetre.getByRole('contentinfo').getByRole('button', { name: 'Cancel' }).click();
  expect((await (await ctx.get(`/api/v1/tasks/${d.tache}`)).json()).state).toBe('running');

  await page.getByRole('button', { name: 'Stop', exact: true }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Stop', exact: true }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText(`Task ${affiche} has been asked to stop.`);

  const fin = await attendreTache(ctx, d.tache, (t) => t.lastRun?.outcome === 'stopped' && t.state === 'scheduled');
  expect(fin.lastRun.durationMs).toBeLessThan(14_000);
  await expect(async () => {
    await page.getByRole('button', { name: 'Reload data' }).click();
    await expect(page.getByText('Stopped (', { exact: false })).toBeVisible({ timeout: 500 });
  }).toPass({ timeout: 10_000 });
  await expect(page.getByRole('button', { name: 'Stop', exact: true })).toBeDisabled();
  await expect(page.getByRole('button', { name: 'Start now' })).toBeEnabled();

  await retirer(ctx, d);
  await ctx.dispose();
});
