// F-DEPOTS-009 : preuve d'écran (Playwright), contre la pile. « Rebuild index » : la tâche de CONTENU est lancée une fois ;
// sur demo-raw, qui a déjà sa tâche « Rebuild search index » (démonstration), c'est elle qui est relancée (pas de refus).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, depot, rawHosted, supprimer } from '../aide-depots';

test('Rebuild index : lancé pour un dépôt neuf et pour demo-raw', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-index')));
  await connecter(page, undefined, undefined, `/admin/repositories/${nom}`);
  await page.getByRole('button', { name: 'Rebuild index' }).click();
  await expect(avis(page)).toContainText(`Index rebuild started for ${nom}.`);
  await page.goto('/admin/repositories/demo-raw');
  await page.getByRole('button', { name: 'Rebuild index' }).click();
  await expect(avis(page)).toContainText('Index rebuild started for demo-raw.');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
