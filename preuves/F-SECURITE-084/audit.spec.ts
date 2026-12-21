// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-SECURITE-084 : audit de la configuration de sécurité (RG-SECURITE-135), dans le journal d'audit d'ADMIN (audit/audit.log
// des deux instances ; capacité « Audit trail » active, démonstration) : utilisateur, rôle, privilège créés, modifiés,
// supprimés ; royaumes et accès invité changés. Les réglages remis sont ceux de la démonstration.
import { audit, capacite } from '../aide-admin';
import { api, expect, test, unique } from '../aide-ecrans';

test('Audit de la sécurité : utilisateur, rôle, privilège, royaumes, accès invité', async () => {
  const ctx = await api();
  expect((await capacite(ctx, 'audit'))?.enabled).toBe(true);
  const u = unique('a84u');
  const r = unique('a84r');
  const p = unique('a84p');
  expect((await ctx.post('/api/v1/security/privileges', { headers: ctx.xsrf, data: {
    name: p, description: 'Preuve', type: 'application', properties: { domain: 'preuve', actions: ['read'] } } })).status()).toBe(201);
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: r, name: r, description: 'Preuve', source: 'local', privileges: [p], roles: [] } })).status()).toBe(201);
  expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
    userId: u, firstName: 'Essai', lastName: 'Audit', email: 'audit@example.org', status: 'active', password: 'preuve-audit-84',
    roles: [r] } })).status()).toBe(201);
  const version = (await (await ctx.get(`/api/v1/security/users/local/${u}`)).json()).version;
  expect((await ctx.put(`/api/v1/security/local-users/${u}`, { headers: ctx.xsrf, data: {
    userId: u, firstName: 'Essai', lastName: 'Audit2', email: 'audit@example.org', status: 'active', roles: [r], version } })).status()).toBe(200);
  expect((await ctx.delete(`/api/v1/security/users/local/${u}`, { headers: ctx.xsrf })).status()).toBe(204);
  expect((await ctx.delete(`/api/v1/security/roles/${r}`, { headers: ctx.xsrf })).status()).toBe(204);
  expect((await ctx.delete(`/api/v1/security/privileges/${p}`, { headers: ctx.xsrf })).status()).toBe(204);
  const royaumes = (await (await ctx.get('/api/v1/security/realms')).json()).active as string[];
  expect((await ctx.put('/api/v1/security/realms', { headers: ctx.xsrf, data: { active: royaumes } })).status()).toBe(200);
  const anonyme = await (await ctx.get('/api/v1/security/anonymous')).json();
  expect((await ctx.put('/api/v1/security/anonymous', { headers: ctx.xsrf, data: { enabled: anonyme.enabled, userId: anonyme.userId, realm: anonyme.realm } })).status()).toBe(200);

  const lu = await audit(ctx, u);
  const user = lu.filter((l) => l.domain === 'security.user');
  expect(user.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'updated', 'deleted']));
  expect(user.find((l) => l.type === 'updated').attributes).toMatchObject({ id: u, name: 'Essai Audit2', source: 'local', roles: r });
  expect(user[0].initiator).toContain('/');
  const role = (await audit(ctx, r)).filter((l) => l.domain === 'security.role');
  expect(role.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'deleted']));
  expect(role[0].attributes.privileges).toBe(p);
  const priv = (await audit(ctx, p)).filter((l) => l.domain === 'security.privilege');
  expect(priv.map((l) => l.type)).toEqual(expect.arrayContaining(['created', 'deleted']));
  expect(priv[0].attributes).toMatchObject({ type: 'application', 'property.domain': 'preuve' });
  const tous = await audit(ctx, '"domain":"security.');
  expect(tous.filter((l) => l.domain === 'security.realm').at(-1)?.attributes.realms).toBe(royaumes.join(', '));
  expect(tous.filter((l) => l.domain === 'security.anonymous').at(-1)?.attributes.enabled).toBe(String(anonyme.enabled));
  await ctx.dispose();
});
