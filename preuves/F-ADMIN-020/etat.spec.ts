// preuve: seule (état commun de la pile : capacité « Public address », unique, créée par la fin du setup)
// F-ADMIN-020 : état et notice d'une capacité : « About » du type, état « active », et l'explication quand elle est coupée.
import { api, expect, test } from '../aide-ecrans';
import { sansAdressePublique } from '../aide-admin';

test('Capacités : état et notice', async () => {
  const ctx = await api();
  const h = { headers: ctx.xsrf };
  await sansAdressePublique(ctx, async () => {
    const types = (await (await ctx.get('/api/v1/capability-types')).json()).items;
    expect(types.filter((t: { id: string; about?: string }) => t.id === 'baseurl' && t.about)).toHaveLength(1);
    let r = await ctx.post('/api/v1/capabilities', { ...h, data: { typeId: 'baseurl', properties: { url: 'https://etat.example.org' } } });
    expect(r.status()).toBe(201);
    const c = await r.json();
    expect(c.state).toBe('active');
    r = await ctx.put(`/api/v1/capabilities/${c.id}`, { ...h, data: { enabled: false, properties: { url: 'https://etat.example.org' } } });
    expect(r.status()).toBe(200);
    const j = await r.json();
    expect(j.state).not.toBe('active');
    expect('stateExplanation' in j).toBe(true);
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, h)).status()).toBe(204);
  });
  await ctx.dispose();
});
