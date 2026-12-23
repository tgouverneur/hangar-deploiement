// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-016 : modifier les paramètres d'une capacité : l'adresse changée est relue.
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : modifier les paramètres', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect(c.state).toBe('active');
    r = await ctx.put(`/api/v1/capabilities/${c.id}`, { ...h, data: { enabled: true, properties: { url: 'https://depots.example.org/hangar' } } });
    expect(r.status()).toBe(200);
    expect((await r.json()).properties.url).toBe('https://depots.example.org/hangar');
    const lu = await (await ctx.get(`/api/v1/capabilities/${c.id}`)).json();
    expect(lu.properties.url).toBe('https://depots.example.org/hangar');
    expect(lu.summary).toContain('depots.example.org');
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
  });
  await ctx.dispose();
});
