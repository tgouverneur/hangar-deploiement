// F-CONTENU-080 : audit du contenu (RG-CONTENU-116, -117), lu dans les journaux d'audit des deux instances : un fichier envoyé
// (composant et fichier « created »), téléchargé (« updated-downloaded »), remplacé par un client sur /repository/ (fichier
// « updated » ou « updated-uploaded »), puis le composant supprimé (« deleted ») ; attributs repository.name et path.
// Une seule entrée par changement en grappe (RG-CONTENU-118).
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, basic, depot, envoiRaw, rawHosted, supprimer, vu } from '../aide-depots';

test('Audit des composants et des fichiers', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await depot(ctx, rawHosted(unique('preuve-aud-cnt')));
  await vu(ctx, nom);
  await envoiRaw(ctx, nom, 'docs', 'a.txt', 'premier');
  expect((await ctx.get(`/repository/${nom}/docs/a.txt`, { headers: basic() })).status()).toBe(200);
  expect((await ctx.put(`/repository/${nom}/docs/a.txt`, { headers: basic(), data: 'second' })).status()).toBe(201);
  const liste = await (await ctx.get(`/api/v1/components?repository=${nom}`)).json();
  expect((await ctx.delete(`/api/v1/components/${liste.items[0].id}`, { headers: ctx.xsrf })).status()).toBe(204);
  let lignes: { domain: string; type: string; attributes?: Record<string, unknown> }[] = [];
  for (let i = 0; i < 20 && !lignes.some((l) => l.domain === 'repository.component' && l.type === 'deleted'); i++) {
    await new Promise((ok) => setTimeout(ok, 500));
    lignes = (await audit(ctx, nom)).filter((l) => l.attributes?.['repository.name'] === nom);
  }
  const vus = (d: string) => lignes.filter((l) => l.domain === d).map((l) => l.type);
  expect(vus('repository.component')).toEqual(expect.arrayContaining(['created', 'deleted']));
  expect(vus('repository.asset')).toEqual(expect.arrayContaining(['created', 'updated-downloaded', 'deleted']));
  expect(vus('repository.asset').some((t) => t === 'updated' || t === 'updated-uploaded')).toBe(true);
  expect(vus('repository.component').filter((t) => t === 'created')).toHaveLength(1);
  expect(lignes.find((l) => l.domain === 'repository.asset')?.attributes?.['path']).toContain('docs/a.txt');
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
