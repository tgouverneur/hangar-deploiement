// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-019 : supprimer une capacité : elle disparaît (404) ; la capacité système « Task scheduler » est refusée.
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : supprimer', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    const r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://hangar.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
    const absent = await ctx.get(`/api/v1/capabilities/${c.id}`);
    expect(absent.status()).toBe(404);
    expect(absent.headers()['content-type']).toContain('application/problem+json');
    const liste = (await (await ctx.get('/api/v1/capabilities')).json()).items;
    const systeme = liste.find((x: { typeId: string }) => x.typeId === 'scheduling.scheduler');
    expect(systeme.system).toBe(true);
    const refus = await ctx.delete(`/api/v1/capabilities/${systeme.id}`, h);
    expect(refus.status()).toBe(409);
    expect(refus.headers()['content-type']).toContain('application/problem+json');
  });
  await ctx.dispose();
});
