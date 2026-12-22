// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-077, cas Z08 (RG-ADMIN-068, Q-ADMIN-006) : grappe gelée, « Build for all instances » puis « Build support ZIP » :
// la fenêtre montre « The server is in read-only mode; changes are refused for now. » et reste ouverte, aucune archive
// n'est lancée sur aucune instance ; par l'API, instanceId null : 503 server.read-only à chaque fois. Après la levée du
// gel, le même geste lance une archive par instance (« Building started (2) »), toutes prêtes ensuite. Pendant le gel,
// une archive pour l'instance qui répond reste possible : F-ADMIN-073/gel.spec.ts.
import { api, connecter, expect } from '../aide-ecrans';
import { instances } from '../aide-admin';
import { GEL, attendrePrete, cartes, degeler, geler, pause, refusGel, test } from '../aide-gel';

const TOUT = { systemInformation: true, threadDump: false, configuration: false, security: false, logs: true, taskLogs: false,
  auditLogs: false, metrics: false, jmx: false, limitFileSizes: true, limitZipSize: true, archivedLogsDays: 0 };

test('Gel : « Build for all instances » refusé en entier, puis accepté après le dégel', async ({ page }) => {
  test.setTimeout(300_000);
  const ctx = await api();
  const liste = await instances(ctx);
  expect(liste.length, 'deux instances').toBe(2);
  await connecter(page);
  let gele = false;
  const avant = await cartes(ctx);
  try {
    await geler(ctx, 'preuve F-ADMIN-077 (Z08)');
    gele = true;
    await page.goto('/operations/support-zip');
    await page.getByRole('button', { name: 'Build for all instances' }).click();
    const d = page.getByRole('dialog', { name: 'Build a support ZIP of every running instance' });
    await d.getByRole('button', { name: 'Build support ZIP' }).click();
    await expect(d.getByText(GEL)).toBeVisible();
    await expect(d).toBeVisible();
    await d.getByRole('button', { name: 'Build support ZIP' }).click();
    await expect(d.getByText(GEL)).toBeVisible();
    for (let k = 0; k < 4; k++) {
      await refusGel(await ctx.post('/api/v1/support-zips', { headers: ctx.xsrf, data: { ...TOUT, instanceId: null } }), 'pour toutes (API)');
    }
    await pause(2000);
    const pendant = await cartes(ctx);
    for (const i of liste) expect(pendant.get(i.id)?.name, `rien de lancé sur ${i.name}`).toBe(avant.get(i.id)?.name);
    await degeler(ctx);
    gele = false;
    await d.getByRole('button', { name: 'Build support ZIP' }).click();
    await expect(page.locator('hds-alert.app-notice')).toContainText('Building started (2)');
    for (const i of liste) await attendrePrete(ctx, i.id, avant.get(i.id)?.name ?? null);
  } finally {
    if (gele) await degeler(ctx);
    await ctx.dispose();
  }
});
