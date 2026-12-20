// F-ADMIN-089 : support ZIP, export de la base de configuration (RG-ADMIN-070) : work/db/<table>.json (courriel, capacités,
// niveaux de journalisation, configuration partagée), secrets « **REDACTED** ». Une capacité « Global webhook » avec un
// secret est créée pour le voir masqué, puis supprimée.
import { api, expect, test, unique } from '../aide-ecrans';
import { archive } from '../aide-admin';

test('Support ZIP : export de la configuration, secrets masqués', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const secret = unique('secret-zip');
  const c = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: {
    typeId: 'webhook.global', properties: { names: ['repository'], url: 'http://backend-1:8080/preuve-zip', secret } } });
  expect(c.status()).toBe(201);
  const id = (await c.json()).id;
  try {
    const { entrees } = await archive(ctx, { configuration: true });
    for (const n of ['email', 'capabilities', 'logging_overrides', 'configuration']) expect(entrees.has(`work/db/${n}.json`), n).toBe(true);
    const caps = entrees.get('work/db/capabilities.json')!.toString();
    expect(caps).toContain(id);
    expect(caps).not.toContain(secret);
    expect(caps).toContain('**REDACTED**');
    const conf = JSON.parse(entrees.get('work/db/configuration.json')!.toString());
    expect(conf.map((x: { cle: string }) => x.cle)).toContain('admin.log-levels');
  } finally {
    expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
  }
  await ctx.dispose();
});
