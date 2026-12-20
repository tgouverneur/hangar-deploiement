// F-ADMIN-151 : identifiant de nœud gardé en base (RG-ADMIN-081, RG-ADMIN-083 ; choix de l'équipe : pas de magasin de clés,
// donc pas de reprise depuis un certificat) : à chaque démarrage, une instance annonce dans cluster.log l'identifiant gardé
// sous son nom ; le dernier annoncé est celui qu'elle porte (GET /instances). cluster.log entier est lu dans le support ZIP
// de chaque instance.
import { api, expect, test } from '../aide-ecrans';
import { archive, instances } from '../aide-admin';

test('Identifiant de nœud repris de la base au démarrage', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const liste = await instances(ctx);
  const vus = new Set<string>();
  for (let i = 0; i < 8 && vus.size < 2; i++) {
    const { entrees, instance } = await archive(ctx, { logs: true, limitFileSizes: false, limitZipSize: false });
    const journal = entrees.get('log/cluster.log')!.toString();
    const annonces = [...journal.matchAll(new RegExp(`Instance ${instance} has id ([0-9A-F]{40}) in cluster `, 'g'))].map((m) => m[1]);
    expect(annonces.length, instance).toBeGreaterThan(0);
    expect(annonces[annonces.length - 1]).toBe(liste.find((x) => x.name === instance)!.id);
    vus.add(instance);
  }
  expect(vus.size).toBe(2);
  await ctx.dispose();
});
