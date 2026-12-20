// F-ADMIN-132 : objets de gestion JMX de Hangar (E-ADMIN-005) : hangar:type=<T>,instance=<nœud> pour Lifecycle,
// AnonymousManager, EventManager, DebugEventInspector, DataStoreManager, BlobStoreManager, RepositoryManager, lus dans
// info/jmx.json du support ZIP de chaque instance (aucun accès JMX distant dans la pile) ; pas d'objet d'envoi S3 parallèle.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('JMX : objets de gestion de chaque instance', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const vus = new Map<string, Record<string, Record<string, unknown>>>();
  for (let i = 0; i < 8 && vus.size < 2; i++) {
    const { entrees, instance } = await archive(ctx, { jmx: true });
    vus.set(instance, JSON.parse(entrees.get('info/jmx.json')!.toString()));
  }
  expect(vus.size).toBe(2);
  const anonyme = (await (await ctx.get('/api/v1/security/anonymous')).json()).enabled;
  for (const [instance, jmx] of vus) {
    const propres = Object.keys(jmx).filter((k) => k.startsWith('hangar:')).sort();
    expect(propres).toEqual(['AnonymousManager', 'BlobStoreManager', 'DataStoreManager', 'DebugEventInspector', 'EventManager',
      'Lifecycle', 'RepositoryManager'].map((t) => `hangar:instance=${instance},type=${t}`));
    expect(jmx[`hangar:instance=${instance},type=Lifecycle`]).toEqual({ Phase: 'TASKS' });
    expect(jmx[`hangar:instance=${instance},type=AnonymousManager`]).toEqual({ Enabled: anonyme });
    expect(typeof jmx[`hangar:instance=${instance},type=EventManager`].CalmPeriod).toBe('boolean');
    expect(Object.keys(jmx).some((k) => /parallel|s3upload/i.test(k))).toBe(false);
  }
  await ctx.dispose();
});
