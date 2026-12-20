// F-ADMIN-088 : support ZIP, informations sur la base (RG-ADMIN-069) : info/dbFileInfo.txt (produit, pilote, latence,
// paramètres de PostgreSQL), avec la case « System information report ».
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : informations sur la base de données', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees } = await archive(ctx, { systemInformation: true });
  const t = entrees.get('info/dbFileInfo.txt')!.toString();
  expect(t).toMatch(/^Database: PostgreSQL 17\.\d/m);
  expect(t).toMatch(/^Driver: PostgreSQL JDBC Driver /m);
  expect(t).toMatch(/^Latency \(ms\): \d+$/m);
  expect(t).toMatch(/^max_connections: \d+$/m);
  await ctx.dispose();
});
