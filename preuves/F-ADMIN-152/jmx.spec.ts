// F-ADMIN-152 : objets JMX du gestionnaire de dépôts, de stockages et de la base (RepositoryManager, BlobStoreManager,
// DataStoreManager) : présents sur chaque instance, sans attribut lisible, comme l'origine (lus dans info/jmx.json).
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('JMX : gestionnaires de dépôts et de stockages', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const vus = new Set<string>();
  for (let i = 0; i < 8 && vus.size < 2; i++) {
    const { entrees, instance } = await archive(ctx, { jmx: true });
    const jmx = JSON.parse(entrees.get('info/jmx.json')!.toString());
    for (const t of ['RepositoryManager', 'BlobStoreManager', 'DataStoreManager']) {
      expect(jmx[`hangar:instance=${instance},type=${t}`], t).toEqual({});
    }
    vus.add(instance);
  }
  expect(vus.size).toBe(2);
  await ctx.dispose();
});
