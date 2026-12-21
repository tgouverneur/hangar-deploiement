// F-SOCLE-054 : liste de choix des sélecteurs de contenu dans le formulaire d'un privilège « Selected content »
// (SECURITE, DEPOTS) : un sélecteur créé par l'API y apparaît ; supprimé, il n'y est plus.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Liste de choix des sélecteurs dans le formulaire de privilège', async ({ page }) => {
  const ctx = await api();
  const nom = unique('preuve-sel');
  expect((await ctx.post('/api/v1/content-selectors', { headers: ctx.xsrf, data: { name: nom, expression: 'format == "raw"' } })).status()).toBe(201);
  try {
    const choix = await (await ctx.get('/api/v1/choices/selectors')).json();
    expect(choix.map((c: { id: string }) => c.id)).toContain(nom);
    await connecter(page, undefined, undefined, '/access/privileges/new');
    await page.getByLabel('Type').selectOption({ label: 'Selected content' });
    const selecteur = page.getByRole('combobox', { name: 'Content selector', exact: true });
    await expect(selecteur.locator('option', { hasText: nom })).toHaveCount(1);
  } finally {
    await ctx.delete(`/api/v1/content-selectors/${nom}`, { headers: ctx.xsrf });
  }
  const apres = await (await ctx.get('/api/v1/choices/selectors')).json();
  expect(apres.map((c: { id: string }) => c.id)).not.toContain(nom);
  await ctx.dispose();
});
