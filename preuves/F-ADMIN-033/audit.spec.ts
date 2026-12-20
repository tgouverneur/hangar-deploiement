// F-ADMIN-033 : audit des niveaux de journalisation (RG-ADMIN-029) : niveau posé (« logging/changed », contexte : le
// journaliseur, attributs logger et level), journaliseur remis par défaut (« changed », level DEFAULT), tous les niveaux
// remis (« logging/reset », contexte system). Les surcharges présentes avant (démonstration) sont remises à la fin.
import { api, expect, test, unique } from '../aide-ecrans';
import { audit } from '../aide-admin';

test('Audit : changement et remise des niveaux de journalisation', async () => {
  const ctx = await api();
  const avant = ((await (await ctx.get('/api/v1/log-levels?size=100')).json()).items as
    { name: string; level: string; overridden: boolean }[]).filter((l) => l.overridden);
  const nom = unique('com.example.audit033');
  const debut = new Date().toISOString().replace('T', ' ').slice(0, 19);
  expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: nom, level: 'TRACE' } })).status()).toBe(200);
  expect((await ctx.delete(`/api/v1/log-levels/${nom}`, { headers: ctx.xsrf })).status()).toBeLessThan(300);
  expect((await ctx.delete('/api/v1/log-levels', { headers: ctx.xsrf })).status()).toBeLessThan(300);
  for (const l of avant) {
    expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: l.name, level: l.level } })).status()).toBe(200);
  }
  // Les deux journaux sont mis bout à bout : les lignes sont remises dans l'ordre de leur heure.
  await expect.poll(async () => (await audit(ctx, nom)).sort((a, b) => a.timestamp.localeCompare(b.timestamp))
    .map((l) => `${l.type}:${l.attributes.level}`), { timeout: 10_000 })
    .toEqual(['changed:TRACE', 'changed:DEFAULT']);
  for (const l of await audit(ctx, nom)) expect(l).toMatchObject({ domain: 'logging', context: nom, attributes: { logger: nom } });
  const remis = (await audit(ctx, '"domain":"logging"')).filter((l) => l.type === 'reset' && l.timestamp >= debut);
  expect(remis.length).toBe(1);
  expect(remis[0].context).toBe('system');
  await ctx.dispose();
});
