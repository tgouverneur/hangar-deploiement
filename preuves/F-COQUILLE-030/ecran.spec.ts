// F-COQUILLE-030 : filtrer une liste (RG-COQUILLE-082, C41) sur Repositories : sans tenir compte des majuscules, « <préfixe>-MAVEN »
// garde les deux dépôts maven sur trois ; un texte sans résultat est cité dans le message vide ; champ vidé : les trois
// reviennent.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, mavenHosted, rawHosted, supprimer } from '../aide-depots';

test('Filtre de liste : majuscules ignorées, message vide qui cite le texte', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const p = unique('filtre');
  const noms = [`${p}-maven-releases`, `${p}-maven-snapshots`, `${p}-raw-docs`];
  await depot(ctx, mavenHosted(noms[0]));
  await depot(ctx, mavenHosted(noms[1], 'SNAPSHOT'));
  await depot(ctx, rawHosted(noms[2]));
  try {
    await connecter(page);
    await page.goto('/admin/repositories');
    const filtre = page.getByRole('searchbox', { name: 'Filter by name, format, kind or storage' });
    const liens = page.locator('hds-table').getByRole('link', { name: new RegExp(`^${p}-`) });
    await filtre.fill(p);
    await expect(liens).toHaveCount(3);
    await filtre.fill(`${p}-MAVEN`.toUpperCase());
    await expect(liens).toHaveCount(2);
    await expect(liens).toHaveText([noms[0], noms[1]]);
    await filtre.fill(`${p}-zzz`);
    await expect(liens).toHaveCount(0);
    await expect(page.getByText(`No repository matches "${p}-zzz".`)).toBeVisible();
    await filtre.fill(p);
    await expect(liens).toHaveCount(3);
  } finally {
    for (const n of noms) await supprimer(ctx, `/api/v1/repositories/${n}`);
    await ctx.dispose();
  }
});
