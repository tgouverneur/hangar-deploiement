// F-ADMIN-027 : webhook global « audit » (RG-ADMIN-028, envoi par TRAITEMENTS) : avec une capacité « Global webhook » sur
// l'événement audit, chaque événement d'audit part en POST vers l'adresse. Récepteur : une instance de la pile elle-même
// (http://backend-1:8080/<chemin unique>, qui répond 404 : aucune adresse extérieure, D-003) ; l'envoi se lit dans
// outbound-request.log (webhook rm:global:audit) de l'instance qui l'a fait et la réception dans request.log de backend-1
// (« Java-http-client »). Capacité supprimée à la fin.
import { api, expect, test, unique } from '../aide-ecrans';
import { journaux } from '../aide-admin';

test('Webhook global : événements d’audit envoyés', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const chemin = unique('preuve-webhook-027');
  const url = `http://backend-1:8080/${chemin}`;
  const cree = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: {
    typeId: 'webhook.global', properties: { names: ['audit'], url, secret: unique('sig') } } });
  expect(cree.status()).toBe(201);
  const id = (await cree.json()).id;
  try {
    expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: `com.example.${chemin}`, level: 'DEBUG' } })).status()).toBe(200);
    expect((await ctx.delete(`/api/v1/log-levels/com.example.${chemin}`, { headers: ctx.xsrf })).status()).toBeLessThan(300);
    await expect.poll(async () => {
      const sortants = [...(await journaux(ctx, 'outbound-request.log')).values()].join('\n');
      return sortants.split('\n').filter((l) => l.startsWith(`POST ${url} 404 `) && l.includes('webhook=rm:global:audit')).length;
    }, { timeout: 30_000 }).toBeGreaterThanOrEqual(2);
    const recus = (await journaux(ctx, 'request.log')).get('backend-1')!;
    expect(recus.split('\n').filter((l) => l.includes(`"POST /${chemin} HTTP/1.1" 404`) && l.includes('Java-http-client')).length)
      .toBeGreaterThanOrEqual(2);
  } finally {
    expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
  }
  await ctx.dispose();
});
