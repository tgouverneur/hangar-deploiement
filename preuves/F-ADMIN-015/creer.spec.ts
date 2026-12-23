// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-015 : créer une capacité (type « Public address ») : adresse invalide refusée sous son champ ; créée, active ;
// une seconde du même type unique est refusée (409). Supprimée à la fin (l'adresse du setup est remise).
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : créer « Public address »', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'pas une adresse' } } });
    expect(r.status()).toBe(400);
    expect((await r.json()).errors[0].field).toContain('url');
    r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', notes: 'preuve', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect([c.typeId, c.enabled, c.state]).toEqual(['baseurl', true, 'active']);
    r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://autre.example.org' } } });
    expect(r.status()).toBe(409);
    expect(r.headers()['content-type']).toContain('application/problem+json');
    const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
    expect(liste.filter((x: { typeId: string }) => x.typeId === 'baseurl').map((x: { id: string }) => x.id)).toEqual([c.id]);
    r = await ctx.delete(`/api/v1/capabilities/${c.id}`, h);
    expect(r.status()).toBe(204);
  });
  await ctx.dispose();
});
