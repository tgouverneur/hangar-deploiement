// F-ADMIN-079 : support ZIP, case « Configuration files » seule (RG-ADMIN-070, choix de l'équipe : configuration effective
// hangar.* au lieu des fichiers etc) : work/hangar.properties, valeurs secrètes masquées ; db_info.properties et exports.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : configuration d’installation épurée', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees } = await archive(ctx, { configuration: true });
  const noms = [...entrees.keys()];
  expect(noms).toContain('work/hangar.properties');
  expect(noms.filter((n) => !n.startsWith('work/'))).toEqual([]);
  const lignes = entrees.get('work/hangar.properties')!.toString().split('\n').filter((l) => l.includes('='));
  expect(lignes.length).toBeGreaterThan(20);
  expect(lignes.every((l) => l.startsWith('hangar.'))).toBe(true);
  for (const l of lignes.filter((x) => /(secret|access-key|mot-de-passe)[^=]*=/.test(x))) expect(l).toMatch(/=\*\*\*\*$/);
  expect(lignes.some((l) => l.startsWith('hangar.stockage.s3.secret-key='))).toBe(true);
  await ctx.dispose();
});
