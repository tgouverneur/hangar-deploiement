// F-CONTENU-006 : preuve d'écran (Playwright), contre la pile. Télécharger un fichier depuis son détail : le lien pointe sur
// /repository/ à l'adresse de la pile (port compris, vérification de la vague 3) et rend le contenu envoyé par l'écran.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, basic, depot, envoiMaven, envoiRaw, mavenHosted, menu, rawHosted, supprimer, titre, vu } from '../aide-depots';

test('Télécharger un fichier depuis Browse', async ({ page }) => {
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-tel')));
  await envoiRaw(ctx, nom, 'docs', 'a.txt', 'contenu à télécharger');
  await vu(ctx, nom);
  await connecter(page, undefined, undefined, `/browse/${nom}?path=docs/a.txt`);
  const lien = page.getByRole('link', { name: '/docs/a.txt', exact: true });
  const adresse = await lien.getAttribute('href');
  expect(adresse).toBe(`${process.env['BASE_URL']}/repository/${nom}/docs/a.txt`);
  const r = await page.request.get(adresse!);
  expect(r.status()).toBe(200);
  expect(await r.text()).toBe('contenu à télécharger');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
