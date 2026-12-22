// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-075, cas Z09 (RG-ADMIN-066, RG-ADMIN-067 ; Q-STOCKAGE-009) : une archive fabriquée avant le gel ; grappe gelée :
// « Download ZIP of {date} » montre « The server is in read-only mode; changes are refused for now. » en haut de la page,
// sans mot de passe redemandé et sans rien télécharger ; par l'API, le téléchargement (sur les deux instances : appels
// répétés par le répartiteur sans affinité) et le ticket sont refusés, 503 server.read-only. Après la levée du gel, la
// même archive se télécharge, à l'écran (sous son nom) et par l'API.
import { MOT_DE_PASSE, UTILISATEUR, api, connecter, expect } from '../aide-ecrans';
import { instances } from '../aide-admin';
import { GEL, attendrePrete, cartes, degeler, geler, refusGel, test } from '../aide-gel';

test('Gel : téléchargement d’un support ZIP refusé, puis rendu après le dégel', async ({ page }) => {
  test.setTimeout(300_000);
  const ctx = await api();
  const [inst] = await instances(ctx);
  const avant = (await cartes(ctx)).get(inst.id)?.name ?? null;
  const r = await ctx.post('/api/v1/support-zips', { headers: ctx.xsrf, data: {
    systemInformation: true, threadDump: false, configuration: false, security: false, logs: false, taskLogs: false,
    auditLogs: false, metrics: false, jmx: false, instanceId: inst.id } });
  expect(r.status(), 'archive d’avant le gel').toBe(202);
  const nom = await attendrePrete(ctx, inst.id, avant);
  const telechargements: string[] = [];
  page.on('download', (d) => telechargements.push(d.suggestedFilename()));
  await connecter(page);
  let gele = false;
  try {
    await geler(ctx, 'preuve F-ADMIN-075 (Z09)');
    gele = true;
    await page.goto('/operations/support-zip');
    const lien = page.getByRole('listitem').filter({ hasText: nom }).getByRole('link', { name: /^Download ZIP of / });
    await lien.click();
    await expect(page.locator('hds-alert.app-notice')).toContainText(GEL);
    await expect(page.getByRole('dialog')).toHaveCount(0);
    for (let k = 0; k < 4; k++) {
      await refusGel(await ctx.get(`/api/v1/support-zips/${nom}/file`), `téléchargement pendant le gel (${k + 1})`);
    }
    for (let k = 0; k < 2; k++) {
      await refusGel(await ctx.post('/api/v1/download-tickets', { headers: ctx.xsrf,
        data: { username: UTILISATEUR, password: MOT_DE_PASSE } }), `ticket pendant le gel (${k + 1})`);
    }
    expect(telechargements, 'rien de téléchargé pendant le gel').toEqual([]);
    await degeler(ctx);
    gele = false;
    for (let k = 0; k < 2; k++) {
      const f = await ctx.get(`/api/v1/support-zips/${nom}/file`, { timeout: 120_000 });
      expect(f.status(), `téléchargement après le dégel (${k + 1})`).toBe(200);
      expect(f.headers()['content-type']).toContain('application/zip');
    }
    await page.reload();
    const attente = page.waitForEvent('download');
    await page.getByRole('listitem').filter({ hasText: nom }).getByRole('link', { name: /^Download ZIP of / }).click();
    expect((await attente).suggestedFilename()).toBe(nom);
  } finally {
    if (gele) await degeler(ctx);
    await ctx.dispose();
  }
});
