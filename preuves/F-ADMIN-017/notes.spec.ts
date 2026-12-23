// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-017 : modifier les notes d'une capacité.
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : modifier les notes', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect(c.notes).toBeNull();
    r = await ctx.put(`/api/v1/capabilities/${c.id}`, { ...h, data: { enabled: true, notes: 'Adresse vue des clients', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(200);
    expect((await r.json()).notes).toBe('Adresse vue des clients');
    const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
    expect(liste.find((x: { id: string }) => x.id === c.id).notes).toBe('Adresse vue des clients');
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
  });
  await ctx.dispose();
});
