// F-DEPOTS-127 : audit des dépôts (Playwright, par l'API de la pile) : création, modification et suppression d'un dépôt
// inscrites dans audit/audit.log de l'instance qui a traité la demande (les deux journaux sont lus) ; aucun secret.
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, depot, rawHosted, supprimer } from '../aide-depots';

test('Audit des dépôts', async () => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-aud')));
  expect((await ctx.put(`/api/v1/repositories/${nom}`, { headers: ctx.xsrf, data: { ...rawHosted(nom), online: false } })).status()).toBe(200);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  const lignes = await audit(ctx, nom);
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'updated', 'deleted']));
  expect(lignes[0].domain).toBe('repository');
  expect(lignes[0].initiator).not.toBe('');
  await ctx.dispose();
});
