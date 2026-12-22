import { APIRequestContext, expect, test as base } from '@playwright/test';

/**
 * Aides des preuves du gel d'ADMIN (rattrapage F ; Q-ADMIN-006, Q-STOCKAGE-009 ; cas L07, Z08, Z09) : gel posé puis levé
 * (5 s pour que les deux instances le voient, D-009), console qui admet aussi les 503 du gel. Par le répartiteur, sans
 * affinité : une demande visant une instance arrive tour à tour sur elle et sur l'autre ; la preuve répète la demande et
 * exige les deux réponses, chacune vérifiée dans ce qu'elle laisse (journal, rapport, carte).
 */
type Ctx = APIRequestContext & { xsrf: Record<string, string> };

export const GEL = 'The server is in read-only mode; changes are refused for now.';
export const pause = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

/** Les erreurs de console font échouer la preuve, sauf les refus ordinaires et le 503 du gel. */
export const test = base.extend<{ erreurs: string[] }>({
  erreurs: [
    async ({ page }, use) => {
      const liste: string[] = [];
      page.on('pageerror', (e) => liste.push(e.message));
      page.on('console', (m) => m.type() === 'error' && !/status of (400|401|403|404|409|501|503)/.test(m.text()) && liste.push(m.text()));
      await use(liste);
      expect(liste).toEqual([]);
    },
    { auto: true },
  ],
});

/** Pose le gel et attend qu'il vaille pour les deux instances. */
export async function geler(ctx: Ctx, raison: string) {
  const r = await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: raison } });
  expect(r.status(), 'gel posé').toBe(200);
  await pause(5500);
}

/** Lève le gel (sans échouer s'il ne l'est plus) et attend qu'il soit levé pour les deux instances. */
export async function degeler(ctx: Ctx) {
  await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf });
  await pause(5500);
}

/** Un refus du gel : 503, problème `server.read-only`, message du contrat. */
export async function refusGel(r: { status(): number; json(): Promise<unknown> }, quoi: string) {
  expect(r.status(), quoi).toBe(503);
  const p = (await r.json()) as { code?: string; detail?: string };
  expect(p.code, quoi).toBe('server.read-only');
  expect(p.detail, quoi).toBe(GEL);
}

/** Les cartes du support ZIP (GET /support-zips) : dernière archive de chaque instance, par identifiant. */
export async function cartes(ctx: Ctx): Promise<Map<string, { name: string; status: string; createdAt: string } | null>> {
  const r = await ctx.get('/api/v1/support-zips');
  expect(r.status()).toBe(200);
  const m = new Map<string, { name: string; status: string; createdAt: string } | null>();
  for (const c of (await r.json()).items) m.set(c.instance.id, c.latest);
  return m;
}

/** Attend que la dernière archive de l'instance soit prête et différente de `sauf` ; rend son nom. */
export async function attendrePrete(ctx: Ctx, instance: string, sauf?: string | null) {
  let nom = '';
  await expect.poll(async () => {
    const z = (await cartes(ctx)).get(instance);
    nom = z && z.status === 'ready' && z.name !== sauf ? z.name : '';
    return z && z.name !== sauf ? z.status : 'absente';
  }, { timeout: 120_000, intervals: [1000] }).toBe('ready');
  return nom;
}
