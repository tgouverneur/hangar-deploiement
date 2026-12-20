// F-ADMIN-108 : identifiant de nœud et de déploiement (RG-ADMIN-081, RG-ADMIN-083) : chaque instance a un identifiant de 40
// chiffres hexadécimaux, distinct de l'autre, et son nom ; la grappe a un identifiant unique, le même vu de chaque instance
// (GET /node-identity), repris dans le rapport d'informations système (hangar-node).
import { api, expect, test } from '../aide-ecrans';
import { instances } from '../aide-admin';

test('Identité des instances et de la grappe', async () => {
  const ctx = await api();
  const liste = await instances(ctx);
  expect(liste).toHaveLength(2);
  for (const i of liste) expect(i.id).toMatch(/^[0-9A-F]{40}$/);
  expect(liste[0].id).not.toBe(liste[1].id);
  const vues = new Map<string, { instanceId: string; clusterId: string }>();
  for (let i = 0; i < 6; i++) {
    const n = await (await ctx.get('/api/v1/node-identity')).json();
    vues.set(n.nodeName, n);
  }
  expect(vues.size).toBe(2);
  const grappes = new Set([...vues.values()].map((v) => v.clusterId));
  expect(grappes.size).toBe(1);
  expect([...grappes][0]).toMatch(/^[0-9a-f-]{36}$/);
  for (const [nom, v] of vues) {
    expect(liste.find((i) => i.name === nom)!.id).toBe(v.instanceId);
    const rapport = await (await ctx.get(`/api/v1/system-information/instances/${v.instanceId}`)).json();
    expect(rapport['hangar-node']).toEqual({ 'node-id': v.instanceId, 'node-name': nom, 'deployment-id': v.clusterId });
  }
  await ctx.dispose();
});
