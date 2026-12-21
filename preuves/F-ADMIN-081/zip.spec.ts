// F-ADMIN-081 : support ZIP, journaux des jours précédents (RG-ADMIN-071, RG-ADMIN-064, RG-ADMIN-065) : avec
// « archivedLogsDays » = 1 et aucune autre case, l'archive ne contient que log/archived-logs/<base>-<date>.log.gz, bases
// hangar, request et audit/audit, dates d'aujourd'hui ou de la veille (UTC), chacun un gzip lisible ; avec 0, aucun.
// Vérification ADMIN, rattrapage E (2026-12-21). Ne se joue que sur une pile qui a tourné plus d'un jour : une pile neuve
// n'a pas de journal de la veille (la rotation est quotidienne) ; l'archive de la veille de l'instance qui répond est exigée.
import { gunzipSync } from 'node:zlib';
import { api, expect, test } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : journaux des jours précédents', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const jour = (n: number) => new Date(Date.now() - n * 86_400_000).toISOString().slice(0, 10);
  const permis = [jour(0), jour(1)];
  const { entrees } = await archive(ctx, { archivedLogsDays: 1, limitFileSizes: false, limitZipSize: false });
  const noms = [...entrees.keys()];
  const forme = /^log\/archived-logs\/(hangar|request|audit\/audit)-(\d{4}-\d\d-\d\d)\.log\.gz$/;
  expect(noms.filter((n) => !forme.test(n) || !permis.includes(forme.exec(n)![2]))).toEqual([]);
  expect(noms).toContain(`log/archived-logs/hangar-${jour(1)}.log.gz`);
  for (const n of noms) {
    expect(gunzipSync(entrees.get(n)!).length, `${n} lisible`).toBeGreaterThan(0);
  }
  const sans = await archive(ctx, { archivedLogsDays: 0, logs: true });
  expect([...sans.entrees.keys()].filter((n) => n.startsWith('log/archived-logs/'))).toEqual([]);
  await ctx.dispose();
});
