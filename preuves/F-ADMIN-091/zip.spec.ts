// F-ADMIN-091 : support ZIP, base de métadonnées (RG-ADMIN-070 ; MetadataDatabase de l'origine : nom et version du produit
// de base de données) : work/db_info.properties, avec la case « Configuration files ».
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : informations de la base de métadonnées', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees } = await archive(ctx, { configuration: true });
  const t = entrees.get('work/db_info.properties')!.toString();
  expect(t).toMatch(/^databaseProductName=PostgreSQL$/m);
  expect(t).toMatch(/^databaseProductVersion=17\.\d/m);
  const sans = await archive(ctx, { security: true });
  expect(sans.entrees.has('work/db_info.properties')).toBe(false);
  await ctx.dispose();
});
