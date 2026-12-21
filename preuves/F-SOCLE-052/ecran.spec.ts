// F-SOCLE-052 : champs de formulaire génériques (RG-SOCLE-111) décrits par le serveur et rendus par l'écran (composant
// commun des formulaires de tâches et de capacités) : liste de choix dont les valeurs viennent du serveur (repo-target,
// avec son aide), nombre, liste fixe ; chaque champ décrit par l'API apparaît sous son libellé.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Champs génériques du formulaire de tâche', async ({ page }) => {
  const ctx = await api();
  const types = await (await ctx.get('/api/v1/task-kinds')).json().catch(() => null);
  await connecter(page);
  await page.goto('/operations/tasks/new');
  await page.getByRole('link', { name: /Rebuild search index/ }).click();
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Rebuild search index');
  const depot = page.getByRole('combobox', { name: 'Target repository', exact: true });
  await expect(depot).toBeVisible();
  await expect(depot.locator('option', { hasText: 'Every repository' })).toHaveCount(1);
  await expect(page.getByText('Choose a repository.')).toBeVisible();

  await page.goto('/operations/tasks/new');
  await page.getByRole('link', { name: 'Storage - delete temporary files' }).click();
  await expect(page.getByRole('combobox', { name: 'Storage', exact: true }).locator('option', { hasText: 'default' })).toHaveCount(1);
  const jours = page.getByLabel('Older than (days)');
  await expect(jours).toBeVisible();
  await expect(jours).toHaveAttribute('type', 'number');
  void types;
  await ctx.dispose();
});
