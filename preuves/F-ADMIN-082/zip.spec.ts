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
  for (const l of lignes) {
    expect(Object.keys(l)).toEqual(['timestamp', 'nodeId', 'initiator', 'domain', 'type', 'context', 'thread', 'attributes']);
    expect(l.timestamp).toMatch(/^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d,\d{3}\+0000$/);
    expect(l.nodeId).toMatch(/^[0-9A-F]{40}$/);
    expect(l.nodeId).not.toBe(autre);
  }
  await ctx.dispose();
});
