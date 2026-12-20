// F-ADMIN-026 : capacité « Global webhook » (webhook.global) : événements au choix (audit, repository), adresse, clé secrète ;
// le secret n'est jamais relu (null, secretsSet) ; adresse obligatoire ; supprimée à la fin.
import { api, expect, test } from '../aide-ecrans';

test('Capacités : webhook global', async () => {
  const ctx = await api();
  const options = await ctx.get('/api/v1/capability-types/webhook.global/fields/names/options');
  expect(await options.json()).toEqual([{ id: 'audit', name: 'audit' }, { id: 'repository', name: 'repository' }]);
  const sansUrl = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'webhook.global', properties: { names: ['audit'] } } });
  expect(sansUrl.status()).toBe(400);
  const cree = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: {
    typeId: 'webhook.global', properties: { names: ['repository'], url: 'http://backend-1:8080/preuve-026', secret: 'secret-026' } } });
  expect(cree.status()).toBe(201);
  const c = await cree.json();
  try {
    expect(c).toMatchObject({ typeId: 'webhook.global', kind: 'Global webhook', state: 'active', secretsSet: ['secret'] });
    expect(c.properties).toEqual({ names: ['repository'], url: 'http://backend-1:8080/preuve-026', secret: null });
    expect(JSON.stringify(await (await ctx.get(`/api/v1/capabilities/${c.id}`)).json())).not.toContain('secret-026');
  } finally {
    expect((await ctx.delete(`/api/v1/capabilities/${c.id}`, { headers: ctx.xsrf })).status()).toBe(204);
  }
  await ctx.dispose();
});
