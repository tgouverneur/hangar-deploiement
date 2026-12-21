// F-ADMIN-132 : objets de gestion JMX de Hangar (E-ADMIN-005, RG-ADMIN-086) : hangar:type=<T>,instance=<nœud> pour Lifecycle,
// AnonymousManager, EventManager, DebugEventInspector, DataStoreManager, BlobStoreManager, RepositoryManager, et l'envoyeur S3
// (S3Uploader, enregistré par STOCKAGE : RG-STOCKAGE-053, -054), lus dans info/jmx.json du support ZIP de chaque instance
// (aucun accès JMX distant dans la pile).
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
      'Lifecycle', 'RepositoryManager', 'S3Uploader'].map((t) => `hangar:instance=${instance},type=${t}`));
    expect(jmx[`hangar:instance=${instance},type=Lifecycle`]).toEqual({ Phase: 'TASKS' });
    expect(jmx[`hangar:instance=${instance},type=AnonymousManager`]).toEqual({ Enabled: anonyme });
    expect(typeof jmx[`hangar:instance=${instance},type=EventManager`].CalmPeriod).toBe('boolean');
    const envoyeur = jmx[`hangar:instance=${instance},type=S3Uploader`];
    expect(typeof envoyeur.Parallelism).toBe('number');
    expect(typeof envoyeur.ChunkSize).toBe('number');
    expect(typeof envoyeur.Restarts).toBe('number');
  }
  await ctx.dispose();
});
