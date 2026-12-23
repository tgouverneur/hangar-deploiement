// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-024 : capacité « Public address » : adresse enregistrée, résumée dans la liste ; adresse sans schéma refusée.
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : Public address', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    const types = (await (await ctx.get('/api/v1/capability-types')).json()).items;
    expect(types.find((t: { id: string }) => t.id === 'baseurl').name).toBe('Public address');
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'hangar.example.org' } } });
    expect(r.status()).toBe(400);
    expect((await r.json()).errors[0].field).toContain('url');
    r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://hangar.example.org:8443/' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect(c.summary).toContain('https://hangar.example.org:8443');
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
  });
  await ctx.dispose();
});
