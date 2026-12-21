// F-ADMIN-082 : support ZIP, case « Audit log files » seule (RG-ADMIN-071) : log/audit/audit.log de l'instance, lignes JSON
// (RG-ADMIN-028) écrites par elle seule : aucune ne porte l'identifiant de l'autre instance (un identifiant effacé, F-ADMIN-107,
// laisse des lignes plus anciennes sous l'identifiant précédent de la même instance). Audit actif dans la démonstration.
import { api, expect, test } from '../aide-ecrans';
import { archive, instances } from '../aide-admin';

test('Support ZIP : journal d’audit', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees, instance } = await archive(ctx, { auditLogs: true });
  expect([...entrees.keys()]).toEqual(['log/audit/audit.log']);
  const autre = (await instances(ctx)).find((i) => i.name !== instance)!.id;
  const lignes = entrees.get('log/audit/audit.log')!.toString().trim().split('\n').map((l) => JSON.parse(l));
  expect(lignes.length).toBeGreaterThan(0);
  // Un journal qui a vécu compte des dizaines de milliers de lignes : contrôle en JavaScript, un seul expect à la fin
  // (4 expect par ligne dépassaient le délai de la preuve).
  const champs = ['timestamp', 'nodeId', 'initiator', 'domain', 'type', 'context', 'thread', 'attributes'].join();
  const fautives = lignes.filter((l) => Object.keys(l).join() !== champs
    || !/^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d,\d{3}\+0000$/.test(l.timestamp)
    || !/^[0-9A-F]{40}$/.test(l.nodeId) || l.nodeId === autre);
  expect(fautives.slice(0, 5), `${fautives.length} ligne(s) fautive(s) sur ${lignes.length}`).toEqual([]);
  await ctx.dispose();
});
