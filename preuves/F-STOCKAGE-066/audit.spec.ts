// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-STOCKAGE-066 : audit de la configuration des stockages (Playwright, par l'API de la pile) : avec « Audit trail » active,
// la création et la suppression d'un stockage sont inscrites ; capacité désactivée, rien n'est inscrit. Rétablie à la fin.
import { api, expect, test, unique } from '../aide-ecrans';

test('Audit des stockages : seulement si « Audit trail » est active', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const audit = (await (await ctx.get('/api/v1/capabilities')).json()).items.find((c: { typeId: string }) => c.typeId === 'audit');
  const lire = async () => {
    let tout = '';
    for (const i of (await (await ctx.get('/api/v1/logs/instances')).json()).items) {
      tout += await (await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=audit/audit.log&last=102400`)).text();
    }
    return tout;
  };
  const cycle = async (nom: string) => {
    const c = await ctx.post('/api/v1/storages', { headers: ctx.xsrf, data: { kind: 'file', name: nom, usageAlert: null, file: { path: nom } } });
    expect(c.status()).toBe(201);
    await expect.poll(async () => (await (await ctx.get(`/api/v1/storages/${nom}`)).json()).status, { timeout: 5000 }).toBe('running');
    await expect.poll(async () => (await (await ctx.get(`/api/v1/storages/${nom}`)).json()).status, { timeout: 5000 }).toBe('running');
    expect((await ctx.delete(`/api/v1/storages/${nom}`, { headers: ctx.xsrf })).status()).toBe(204);
  };
  const regler = async (actif: boolean) => {
    const r = await ctx.put(`/api/v1/capabilities/${audit.id}`, { headers: ctx.xsrf, data: { enabled: actif, properties: {} } });
    expect(r.status()).toBe(200);
    await new Promise((ok) => setTimeout(ok, 5000)); // vu par les deux instances (D-009)
  };
  try {
    await regler(false);
    const muet = unique('audit-off');
    await cycle(muet);
    expect(await lire()).not.toContain(muet);
    await regler(true);
    const vu = unique('audit-on');
    await cycle(vu);
    const lignes = (await lire()).split('\n').filter((l) => l.includes(vu)).map((l) => JSON.parse(l));
    expect(lignes.map((l) => l.domain)).toContain('blobstore');
    expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'deleted']));
  } finally {
    await ctx.put(`/api/v1/capabilities/${audit.id}`, { headers: ctx.xsrf, data: { enabled: true, properties: {} } });
    await ctx.dispose();
  }
});
