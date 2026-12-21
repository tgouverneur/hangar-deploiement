// preuve: seule (état commun de la pile : capacité « Audit trail » active, que d'autres preuves coupent)
// F-TRAITEMENTS-039 : mise en file et envoi d'un appel webhook (RG-TRAITEMENTS-062 à RG-TRAITEMENTS-065), reçu par le
// récepteur de webhooks de la pile (D-027) : une capacité « Global webhook » sur l'événement audit, avec une clé de signature ;
// un événement d'audit (niveau de journalisation posé) → un seul appel pour la grappe (RG-TRAITEMENTS-065), POST JSON avec
// X-Hangar-Webhook-ID rm:global:audit, X-Hangar-Webhook-Delivery (UUID), X-Hangar-Webhook-Signature = HMAC-SHA1 du corps
// avec la clé, en hexadécimal minuscule (RG-TRAITEMENTS-064) ; corps : timestamp ISO, nodeId de l'instance, initiator
// « <utilisateur>/<adresse> », l'enregistrement d'audit. Une capacité sans clé : appel sans signature. Capacités retirées.
import { createHmac } from 'node:crypto';
import { api, expect, test, unique, UTILISATEUR } from '../aide-ecrans';

const WEBHOOKS = process.env['HANGAR_WEBHOOKS'] ?? 'http://127.0.0.1:8090';
type Appel = { methode: string; chemin: string; entetes: Record<string, string>; corps: string; json: any };

async function appels(chemin: string): Promise<Appel[]> {
  const r = await fetch(`${WEBHOOKS}/_appels?chemin=${encodeURIComponent(chemin)}`);
  expect(r.status).toBe(200);
  return (await r.json()) as Appel[];
}

test('Webhook : appel signé, un seul pour la grappe, avec nœud et initiateur', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const audit = (await (await ctx.get('/api/v1/capabilities')).json()).items
    .find((c: { typeId: string }) => c.typeId === 'audit');
  expect(audit?.enabled, 'capacité « Audit trail » active (démonstration)').toBe(true);
  const chemin = `/f-traitements-039/${unique('signe')}`;
  const sansCle = `/f-traitements-039/${unique('sans-cle')}`;
  const cle = unique('cle');
  const ids: string[] = [];
  try {
    for (const [c, secret] of [[chemin, cle], [sansCle, undefined]] as const) {
      const cree = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: {
        typeId: 'webhook.global', properties: { names: ['audit'], url: `http://recepteur-webhooks:8080${c}`, ...(secret ? { secret } : {}) } } });
      expect(cree.status(), await cree.text()).toBe(201);
      ids.push((await cree.json()).id);
    }
    // X-002 : l'abonnement est vu par toutes les instances en 5 s au plus (D-009).
    await new Promise((ok) => setTimeout(ok, 6000));
    const journal = `com.example.${unique('preuve039')}`;
    expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: journal, level: 'DEBUG' } })).status()).toBe(200);

    const duJournal = async (c: string) => (await appels(c)).filter((a) => a.corps.includes(journal));
    await expect.poll(async () => (await duJournal(chemin)).length, { timeout: 30_000 }).toBeGreaterThanOrEqual(1);
    await expect.poll(async () => (await duJournal(sansCle)).length, { timeout: 30_000 }).toBeGreaterThanOrEqual(1);
    // Un seul appel par abonnement pour toute la grappe (RG-TRAITEMENTS-065) : rien d'autre n'arrive ensuite.
    await new Promise((ok) => setTimeout(ok, 3000));
    const recus = await duJournal(chemin);
    expect(recus).toHaveLength(1);
    const a = recus[0];
    expect(a.methode).toBe('POST');
    expect(a.entetes['Content-Type']).toContain('application/json');
    expect(a.entetes['X-Hangar-Webhook-ID']).toBe('rm:global:audit');
    expect(a.entetes['X-Hangar-Webhook-Delivery']).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
    expect(a.entetes['X-Hangar-Webhook-Signature']).toBe(createHmac('sha1', cle).update(Buffer.from(a.corps, 'utf8')).digest('hex'));
    expect(Object.keys(a.entetes).some((k) => /nexus/i.test(k))).toBe(false);
    expect(a.json.timestamp).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/);
    // nodeId : identifiant de l'instance (comme l'enregistrement d'audit, RG-ADMIN-028 ; preuve F-ADMIN-027), pas son nom.
    expect(a.json.nodeId).toMatch(/^[0-9A-F]{40}$/);
    expect(a.json.initiator).toMatch(new RegExp(`^${UTILISATEUR}/`));
    expect(a.json.audit).toBeTruthy();
    expect(JSON.stringify(a.json.audit)).toContain(journal);

    const sans = await duJournal(sansCle);
    expect(sans).toHaveLength(1);
    expect(sans[0].entetes['X-Hangar-Webhook-ID']).toBe('rm:global:audit');
    expect(sans[0].entetes['X-Hangar-Webhook-Signature']).toBeUndefined();
    expect((await ctx.delete(`/api/v1/log-levels/${journal}`, { headers: ctx.xsrf })).status()).toBeLessThan(300);
  } finally {
    for (const id of ids) expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
    await ctx.dispose();
  }
});
