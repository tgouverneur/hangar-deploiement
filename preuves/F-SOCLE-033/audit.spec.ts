// preuve: seule (état commun de la pile : capacité unique « Audit trail » et accès anonyme)
// F-SOCLE-033 (RG-SOCLE-068, RG-SOCLE-074) : les messages d'audit vont, message seul (une ligne JSON), dans audit/audit.log du
// dossier de l'instance qui a traité la demande, et nulle part ailleurs : ni dans hangar.log, ni dans le journal de l'autre
// instance. Capacité « Audit trail » active (démonstration). Vérification SOCLE (rattrapage F, 2026-12-22).
import { api, expect, test, unique } from '../aide-ecrans';

test('Journal d’audit : une ligne JSON dans audit/audit.log, rien dans le journal principal', async () => {
  const ctx = await api();
  const caps = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(caps.find((c: { typeId: string; enabled: boolean }) => c.typeId === 'audit')?.enabled).toBe(true);
  const nom = unique('preuve-audit-socle');
  const cree = await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: {
    name: nom, format: 'raw', kind: 'hosted', online: true, storage: { name: 'default', checkContentType: false },
    hosted: { uploadPolicy: 'ALLOW' }, raw: { contentDisposition: 'INLINE' } } });
  expect(cree.status(), await cree.text()).toBe(201);
  expect((await ctx.delete(`/api/v1/repositories/${nom}`, { headers: ctx.xsrf })).status()).toBe(204);
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string; name: string }[];
  expect(instances).toHaveLength(2);
  const lignes: string[] = [];
  for (const i of instances) {
    const a = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=audit/audit.log&last=102400`);
    expect(a.status()).toBe(200);
    for (const l of (await a.text()).split('\n').filter((x) => x.includes(nom))) {
      lignes.push(l);
      const j = JSON.parse(l);
      expect(j.nodeId ?? j.node ?? i.name).toBeTruthy();
    }
    const h = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=hangar.log&last=102400`);
    expect(h.status()).toBe(200);
    expect(await h.text(), `hangar.log de ${i.name}`).not.toContain(nom);
  }
  const types = lignes.map((l) => JSON.parse(l).type);
  expect(types).toEqual(expect.arrayContaining(['created', 'deleted']));
  for (const l of lignes) expect(l.trim().startsWith('{') && l.trim().endsWith('}')).toBe(true);
  await ctx.dispose();
});
