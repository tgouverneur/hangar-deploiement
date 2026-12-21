// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-ADMIN-030 : journal d'audit (Playwright, par l'API de la pile) : une capacité créée puis supprimée est inscrite dans
// audit/audit.log de l'instance qui a traité la demande (une ou l'autre : les deux journaux sont lus). F-ADMIN-031 : audit
// des capacités. Capacité « Audit trail » active (démonstration).
import { api, expect, test } from '../aide-ecrans';

test('Audit : création et suppression d’une capacité inscrites', async () => {
  const ctx = await api();
  const caps = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  expect(caps.find((c: { typeId: string; enabled: boolean }) => c.typeId === 'audit')?.enabled).toBe(true);
  for (const c of caps) if (c.typeId === 'baseurl') await ctx.delete(`/api/v1/capabilities/${c.id}`, { headers: ctx.xsrf });
  const cree = await ctx.post('/api/v1/capabilities', {
    headers: ctx.xsrf, data: { typeId: 'baseurl', properties: { url: 'https://audit-preuve.example.org' } },
  });
  expect(cree.status()).toBe(201);
  const id = (await cree.json()).id;
  expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items;
  expect(instances).toHaveLength(2);
  let tout = '';
  for (const i of instances) {
    const r = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=audit/audit.log&last=102400`);
    expect(r.status()).toBe(200);
    tout += await r.text();
  }
  const lignes = tout.split('\n').filter((l) => l.includes(id)).map((l) => JSON.parse(l));
  expect(lignes.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'deleted']));
  expect(lignes[0].domain).toBe('capability');
  expect(lignes[0].initiator).not.toBe('');
  await ctx.dispose();
});
