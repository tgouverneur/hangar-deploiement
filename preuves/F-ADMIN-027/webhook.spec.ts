// F-ADMIN-027 : webhook global « audit » (RG-ADMIN-028, envoi par TRAITEMENTS, RG-TRAITEMENTS-063 et -064) : avec une
// capacité « Global webhook » sur l'événement audit, chaque événement d'audit part en POST JSON vers l'adresse, signé par
// HMAC-SHA1 du corps avec le secret. Récepteur : le récepteur de webhooks de la pile (D-027,
// http://recepteur-webhooks:8080/<chemin unique>, aucune adresse extérieure), dont le journal est relu par
// GET HANGAR_WEBHOOKS/_appels?chemin=… Capacité supprimée à la fin.
import { createHmac } from 'node:crypto';
import { request } from '@playwright/test';
import { api, expect, test, unique } from '../aide-ecrans';

type Appel = { methode: string; chemin: string; entetes: Record<string, string>; corps: string; json: unknown };

function entete(a: Appel, nom: string): string | undefined {
  return Object.entries(a.entetes).find(([k]) => k.toLowerCase() === nom.toLowerCase())?.[1];
}

test('Webhook global : événements d’audit envoyés au récepteur', async () => {
  test.setTimeout(60_000);
  const recepteur = process.env.HANGAR_WEBHOOKS;
  expect(recepteur, 'HANGAR_WEBHOOKS (journal du récepteur de webhooks, D-027)').toBeTruthy();
  const journal = await request.newContext({ baseURL: recepteur });
  const ctx = await api();
  const chemin = unique('preuve-webhook-027');
  const secret = unique('sig');
  const cree = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: {
    typeId: 'webhook.global', properties: { names: ['audit'], url: `http://recepteur-webhooks:8080/${chemin}`, secret } } });
  expect(cree.status()).toBe(201);
  const id = (await cree.json()).id;
  try {
    // Deux événements d'audit : un niveau de journal posé puis retiré.
    expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: `com.example.${chemin}`, level: 'DEBUG' } })).status()).toBe(200);
    expect((await ctx.delete(`/api/v1/log-levels/com.example.${chemin}`, { headers: ctx.xsrf })).status()).toBeLessThan(300);
    let appels: Appel[] = [];
    await expect.poll(async () => {
      appels = await (await journal.get(`/_appels?chemin=/${chemin}`)).json();
      return appels.length;
    }, { timeout: 30_000 }).toBeGreaterThanOrEqual(2);
    for (const a of appels) {
      expect(a.methode).toBe('POST');
      expect(a.chemin).toBe(`/${chemin}`);
      expect(entete(a, 'X-Hangar-Webhook-ID')).toBe('rm:global:audit');
      expect(entete(a, 'X-Hangar-Webhook-Delivery')).toMatch(/^[0-9a-f-]{36}$/);
      expect(entete(a, 'Content-Type')).toContain('application/json');
      expect(entete(a, 'X-Hangar-Webhook-Signature')).toBe(createHmac('sha1', secret).update(Buffer.from(a.corps, 'utf8')).digest('hex'));
      expect(a.json).not.toBeNull();
      // RG-ADMIN-028 : nodeId de l'enregistrement d'audit (identifiant de l'instance, comme audit.log), pas son nom
      // (vérification ADMIN, rattrapage E : backend-1 ou backend-2 était envoyé).
      expect((a.json as { nodeId?: string }).nodeId).toMatch(/^[0-9A-F]{40}$/);
    }
    expect(appels.map((a) => a.corps).join('\n')).toContain(`com.example.${chemin}`);
  } finally {
    expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
    await journal.dispose();
  }
  await ctx.dispose();
});
