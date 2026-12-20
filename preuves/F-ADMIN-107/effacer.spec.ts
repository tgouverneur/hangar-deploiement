// F-ADMIN-107 : effacer l'identifiant d'une instance (RG-ADMIN-082) : 204, effet au prochain démarrage seulement (l'instance
// garde son identifiant d'ici là) ; identifiant inconnu : 404 ; droit de tout faire exigé (alice, demo-dev : 403).
import { request } from '@playwright/test';
import { api, expect, test } from '../aide-ecrans';
import { instances } from '../aide-admin';

test('Identité : effacer l’identifiant d’une instance', async () => {
  const ctx = await api();
  const avant = await instances(ctx);
  const cible = avant.find((i) => i.name === 'backend-2')!;
  expect((await ctx.delete('/api/v1/instances/0000DEADBEEF/identity', { headers: ctx.xsrf })).status()).toBe(404);
  const alice = await request.newContext({ baseURL: process.env['BASE_URL'] });
  await alice.get('/api/v1/session');
  expect((await alice.post('/api/v1/session', { data: { username: 'alice', password: 'demo-alice-2026' } })).status()).toBe(200);
  const xa = (await alice.storageState()).cookies.find((k) => k.name === 'XSRF-TOKEN')!.value;
  expect((await alice.delete(`/api/v1/instances/${cible.id}/identity`, { headers: { 'X-XSRF-TOKEN': xa } })).status()).toBe(403);
  await alice.dispose();
  expect((await ctx.delete(`/api/v1/instances/${cible.id}/identity`, { headers: ctx.xsrf })).status()).toBe(204);
  for (let i = 0; i < 4; i++) {
    expect((await instances(ctx)).find((x) => x.name === 'backend-2')!.id).toBe(cible.id);
  }
  await ctx.dispose();
});
