// F-SOCLE-057 (RG-SOCLE-119, RG-SOCLE-071) : verrou de ressource réparti. Un envoi maven reconstruit la métadonnée du
// composant sous le verrou de grappe de cette métadonnée : l'instance qui traite l'envoi le prend, pour une durée donnée, à
// son nom (« <nœud>/<identifiant du processus> »), puis le rend ; prise et retrait sont écrits dans son journal de grappe
// (cluster.log), pas dans celui de l'autre instance. Exclusivité et expiration après un arrêt brutal : tests du serveur
// (MecanismesTest.verrouReparti). Vérification SOCLE (rattrapage F, 2026-12-22).
import { api, expect, test, unique } from '../aide-ecrans';
import { envoiMaven, mavenHosted, supprimer } from '../aide-depots';

test('Verrou de grappe pris puis rendu par l’instance qui traite l’envoi', async () => {
  const ctx = await api();
  const nom = unique('preuve-verrou');
  const cree = await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: mavenHosted(nom) });
  expect(cree.status(), await cree.text()).toBe(201);
  await envoiMaven(ctx, nom, 'com.example.verrou', 'preuve', '1.0.0');
  const ressource = `formats-maven-metadata:${nom}/com/example/verrou/preuve/maven-metadata.xml`;
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string; name: string }[];
  expect(instances).toHaveLength(2);
  const parInstance = new Map<string, string[]>();
  for (const i of instances) {
    const c = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=cluster.log&last=102400`);
    expect(c.status()).toBe(200);
    parInstance.set(i.name, (await c.text()).split('\n').filter((l) => l.includes(`Lock ${ressource} `)));
  }
  const avec = [...parInstance.entries()].filter(([, l]) => l.length > 0);
  expect(avec, 'une seule instance a pris le verrou').toHaveLength(1);
  const [noeud, lignes] = avec[0];
  const prise = lignes.find((l) => l.includes(' taken by '));
  expect(prise).toMatch(new RegExp(` ${noeud} \\S+ \\S+ - Lock \\S+ taken by ${noeud}/[0-9a-f]{8} for PT1M$`));
  const detenteur = prise!.match(/taken by (\S+) for/)![1];
  expect(lignes.some((l) => l.endsWith(`Lock ${ressource} released by ${detenteur}`))).toBe(true);
  await supprimer(ctx, `/api/v1/repositories/${nom}`);
  await ctx.dispose();
});
