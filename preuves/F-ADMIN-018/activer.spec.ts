// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-018 : désactiver puis réactiver une capacité : état « disabled » puis « active ».
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : désactiver puis réactiver', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    r = await ctx.put(`/api/v1/capabilities/${c.id}`, { ...h, data: { enabled: false, properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(200);
    let j = await r.json();
    expect(j.enabled).toBe(false);
    expect(j.state).not.toBe('active');
    r = await ctx.put(`/api/v1/capabilities/${c.id}`, { ...h, data: { enabled: true, properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(200);
    j = await r.json();
    expect([j.enabled, j.state]).toEqual([true, 'active']);
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
  });
  await ctx.dispose();
});
