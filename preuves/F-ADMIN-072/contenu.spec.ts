// F-ADMIN-072, cas Z07 (RG-ADMIN-064, RG-ADMIN-071, RG-ADMIN-099 ; Q-ADMIN-007) : la fenêtre « Build new ZIP » propose neuf
// cases de contenu, sans « Replication logs » ; une archive fabriquée à l'écran avec tout coché n'a ni log/jvm.log ni
// log/replication/, mais bien ses journaux (log/) ; la case retirée est refusée par le serveur (replicationLogs : 400
// request.malformed), et l'archive faite aussitôt avec tout coché n'en a pas plus.
import { api, connecter, expect, test } from '../aide-ecrans';
import { archive, instances, lireZip } from '../aide-admin';
import { attendrePrete, cartes } from '../aide-gel';

const NEUF = ['System report', 'Thread dump', 'Configuration', 'Security configuration', 'Server logs', 'Task logs',
  'Audit trail', 'Metrics', 'JMX data'];
const TOUT = { systemInformation: true, threadDump: true, configuration: true, security: true, logs: true, taskLogs: true,
  auditLogs: true, metrics: true, jmx: true, limitFileSizes: true, limitZipSize: true, archivedLogsDays: 0 };

function sansObjet(entrees: Map<string, Buffer>, quoi: string) {
  const noms = [...entrees.keys()];
  expect(noms.filter((n) => n.endsWith('log/jvm.log')), `${quoi} : log/jvm.log`).toEqual([]);
  expect(noms.filter((n) => n.includes('log/replication/')), `${quoi} : log/replication/`).toEqual([]);
  expect(noms.some((n) => n.startsWith('log/')), `${quoi} : journaux présents`).toBe(true);
}

test('Support ZIP : neuf cases, ni jvm.log ni journaux de réplication', async ({ page }) => {
  test.setTimeout(180_000);
  const ctx = await api();
  const liste = await instances(ctx);
  await connecter(page);
  await page.goto('/operations/support-zip');
  const carte = page.getByRole('list', { name: 'Instances' }).getByRole('listitem').first();
  const nomInstance = (await carte.getByRole('heading').innerText()).trim();
  const inst = liste.find((i) => i.name === nomInstance);
  expect(inst, `instance « ${nomInstance} »`).toBeTruthy();
  const avant = (await cartes(ctx)).get(inst!.id)?.name ?? null;
  await carte.getByRole('button', { name: 'Build new ZIP' }).click();
  const d = page.getByRole('dialog', { name: `Build a support ZIP of ${nomInstance}` });
  await expect(d).toBeVisible();
  const cases = d.getByRole('group', { name: 'Contents' }).getByRole('checkbox');
  await expect(cases).toHaveCount(9);
  for (const l of NEUF) await expect(d.getByRole('checkbox', { name: l, exact: true })).toBeVisible();
  await expect(d.getByText(/replication/i)).toHaveCount(0);
  for (const l of NEUF) await d.getByRole('checkbox', { name: l, exact: true }).check();
  await d.getByRole('button', { name: 'Build support ZIP' }).click();
  await expect(page.locator('hds-alert.app-notice')).toContainText('Building started');
  const nom = await attendrePrete(ctx, inst!.id, avant);
  const f = await ctx.get(`/api/v1/support-zips/${nom}/file`, { timeout: 120_000 });
  expect(f.status()).toBe(200);
  const entrees = lireZip(await f.body());
  for (const n of ['info/sysinfo.json', 'info/threads.txt']) expect([...entrees.keys()], `archive de l'écran : ${n}`).toContain(n);
  sansObjet(entrees, 'archive fabriquée à l’écran, tout coché');

  const r = await ctx.post('/api/v1/support-zips', { headers: ctx.xsrf, data: { ...TOUT, instanceId: inst!.id, replicationLogs: true } });
  expect(r.status(), 'replicationLogs refusé').toBe(400);
  expect((await r.json()).code).toBe('request.malformed');
  sansObjet((await archive(ctx, TOUT)).entrees, 'archive aussitôt, tout coché');
  await ctx.dispose();
});
