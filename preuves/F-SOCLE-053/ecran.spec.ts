// F-SOCLE-053 : liste de choix des dépôts dans un formulaire de tâche (TRAITEMENTS) : les dépôts par nom, puis « Every
// repository » en fin de liste (RG-SOCLE-112) ; le choix est enregistré avec la tâche (relu par l'API), puis la tâche est supprimée.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Liste de choix des dépôts dans le formulaire de tâche', async ({ page }) => {
  const ctx = await api();
  const choix = await (await ctx.get('/api/v1/choices/repositories?facet=search-index&entries=all')).json();
  expect(choix[choix.length - 1]).toEqual({ id: '*', name: 'Every repository' });
  const nom = unique('preuve-choix');
  await connecter(page);
  await page.goto('/operations/tasks/new');
  await page.getByRole('link', { name: /Rebuild search index/ }).click();
  const depot = page.getByRole('combobox', { name: 'Target repository', exact: true });
  const options = depot.locator('option');
  await expect(options.filter({ hasText: 'Every repository' })).toHaveCount(1);
  for (const c of choix.slice(0, 3)) await expect(options.filter({ hasText: c.name })).not.toHaveCount(0);
  await page.getByLabel('Name of the task').fill(nom);
  await depot.selectOption({ label: 'Every repository' });
  await page.getByRole('button', { name: 'Create' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('has been created.');
  const lu = await (await ctx.get(`/api/v1/tasks?q=${nom}`)).json();
  const tache = await (await ctx.get(`/api/v1/tasks/${lu.items[0].id}`)).json();
  expect(tache.properties.repositoryName).toBe('*');
  await ctx.delete(`/api/v1/tasks/${lu.items[0].id}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
