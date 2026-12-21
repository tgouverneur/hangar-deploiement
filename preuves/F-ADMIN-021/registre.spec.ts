// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-ADMIN-021 : registre et cycle de vie des capacités (RG-ADMIN-013, RG-ADMIN-018, RG-ADMIN-021) : chaque capacité listée a
// un type exposé et un état ; la capacité système de l'ordonnanceur est active ; une capacité « Public address » créée puis
// coupée est vue « off » par les deux instances (table lue à chaque appel), puis « active » une fois remise ; supprimée,
// elle disparaît.
import { api, expect, test } from '../aide-ecrans';

test('Capacités : registre, états, vus par toute la grappe', async () => {
  const ctx = await api();
  const types = ((await (await ctx.get('/api/v1/capability-types')).json()).items as { id: string }[]).map((t) => t.id);
  const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items as
    { id: string; typeId: string; state: string; system: boolean }[];
  for (const c of liste) {
    expect(types, c.typeId).toContain(c.typeId);
    expect(['active', 'off', 'waiting', 'failed']).toContain(c.state);
  }
  expect(liste.find((c) => c.typeId === 'scheduling.scheduler')).toMatchObject({ state: 'active', system: true });
  for (const c of liste.filter((x) => x.typeId === 'baseurl')) await ctx.delete(`/api/v1/capabilities/${c.id}`, { headers: ctx.xsrf });
  const proprietes = { url: 'https://registre.example.org' };
  const cree = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'baseurl', properties: proprietes } });
  expect(cree.status()).toBe(201);
  const id = (await cree.json()).id;
  try {
    const lire = async () => (await (await ctx.get(`/api/v1/capabilities/${id}`)).json()).state;
    expect((await ctx.put(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf, data: { enabled: false, properties: proprietes } })).status()).toBe(200);
    for (let i = 0; i < 4; i++) expect(await lire()).toBe('off');
    expect((await ctx.put(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf, data: { enabled: true, properties: proprietes } })).status()).toBe(200);
    for (let i = 0; i < 4; i++) expect(await lire()).toBe('active');
  } finally {
    expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
  }
  for (let i = 0; i < 2; i++) expect((await ctx.get(`/api/v1/capabilities/${id}`)).status()).toBe(404);
  await ctx.dispose();
});
