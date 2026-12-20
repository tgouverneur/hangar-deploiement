// F-ADMIN-078 : support ZIP, case « System information report » seule (RG-ADMIN-069) : info/sysinfo.json (rapport, secrets
// masqués), info/dbFileInfo.txt, info/healthcheck.json de l'instance qui fabrique l'archive ; aucune autre partie.
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : rapport d’informations système', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const { entrees, instance } = await archive(ctx, { systemInformation: true });
  expect([...entrees.keys()].sort()).toEqual(['info/dbFileInfo.txt', 'info/healthcheck.json', 'info/sysinfo.json']);
  const rapport = JSON.parse(entrees.get('info/sysinfo.json')!.toString());
  expect(Object.keys(rapport)).toEqual(expect.arrayContaining(['hangar-status', 'hangar-node', 'hangar-properties',
    'system-environment', 'system-runtime']));
  expect(rapport['hangar-node']['node-name']).toBe(instance);
  for (const [k, v] of Object.entries(rapport['system-environment'] as Record<string, string>)) {
    if (/PASSWORD|SECRET|ACCESS_KEY/.test(k)) expect(v, k).toBe('****');
  }
  expect(entrees.get('info/dbFileInfo.txt')!.toString()).toMatch(/^Database: PostgreSQL 17/);
  const sante = JSON.parse(entrees.get('info/healthcheck.json')!.toString());
  expect(sante.instance.name).toBe(instance);
  expect(sante.checks.length).toBeGreaterThan(5);
  await ctx.dispose();
});
