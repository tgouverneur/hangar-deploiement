// F-ADMIN-080 : support ZIP, case « Log files » seule (RG-ADMIN-071) : log/hangar.log, log/request.log, log/cluster.log de
// l'instance qui fabrique l'archive ; ni audit, ni journaux de tâches.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : journaux de l’instance', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees, instance } = await archive(ctx, { logs: true });
  const noms = [...entrees.keys()];
  expect(noms).toEqual(expect.arrayContaining(['log/hangar.log', 'log/request.log', 'log/cluster.log']));
  expect(noms.filter((n) => !n.startsWith('log/') || n.startsWith('log/audit/') || n.startsWith('log/tasks/'))).toEqual([]);
  expect(entrees.get('log/hangar.log')!.toString()).toContain(` ${instance} `);
  await ctx.dispose();
});
