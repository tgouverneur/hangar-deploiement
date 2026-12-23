import { APIRequestContext, expect } from '@playwright/test';
import { inflateRawSync } from 'node:zlib';

/**
 * Aides des preuves ADMIN (rattrapage C) : lecture d'une archive ZIP (support ZIP), journaux des deux instances, contrôles
 * de santé de chaque instance. Rien n'est cru : tout est relu dans la réponse de la pile.
 */

type Ctx = APIRequestContext & { xsrf: Record<string, string> };

/** Les entrées d'une archive ZIP (répertoire central, méthodes « stored » et « deflate »), sans le préfixe commun. */
export function lireZip(zip: Buffer): Map<string, Buffer> {
  let fin = zip.length - 22;
  while (fin >= 0 && zip.readUInt32LE(fin) !== 0x06054b50) fin--;
  expect(fin, 'fin du répertoire central').toBeGreaterThanOrEqual(0);
  const n = zip.readUInt16LE(fin + 10);
  let p = zip.readUInt32LE(fin + 16);
  const brutes = new Map<string, Buffer>();
  for (let i = 0; i < n; i++) {
    expect(zip.readUInt32LE(p)).toBe(0x02014b50);
    const methode = zip.readUInt16LE(p + 10);
    const taille = zip.readUInt32LE(p + 20);
    const lnom = zip.readUInt16LE(p + 28), lextra = zip.readUInt16LE(p + 30), lcomm = zip.readUInt16LE(p + 32);
    const local = zip.readUInt32LE(p + 42);
    const nom = zip.subarray(p + 46, p + 46 + lnom).toString('utf8');
    const debut = local + 30 + zip.readUInt16LE(local + 26) + zip.readUInt16LE(local + 28);
    const donnees = zip.subarray(debut, debut + taille);
    brutes.set(nom, methode === 8 ? inflateRawSync(donnees) : Buffer.from(donnees));
    p += 46 + lnom + lextra + lcomm;
  }
  const r = new Map<string, Buffer>();
  for (const [nom, b] of brutes) {
    const i = nom.indexOf('/');
    if (i >= 0 && i < nom.length - 1) r.set(nom.slice(i + 1), b);
  }
  return r;
}

/** Toutes les cases du support ZIP décochées : chaque preuve coche les siennes. */
export const RIEN = {
  systemInformation: false, threadDump: false, configuration: false, security: false, logs: false, taskLogs: false,
  auditLogs: false, metrics: false, jmx: false,
};

/** Le support ZIP de l'instance qui répond (POST /support-zips/now), lu ; et le nom de cette instance. */
export async function archive(ctx: Ctx, options: Record<string, unknown>) {
  const r = await ctx.post('/api/v1/support-zips/now', { headers: ctx.xsrf, data: { ...RIEN, ...options }, timeout: 120_000 });
  expect(r.status()).toBe(200);
  expect(r.headers()['content-type']).toContain('application/zip');
  const nom = /filename="support-(.+)-\d{8}-\d{6}-\d+\.zip"/.exec(r.headers()['content-disposition'] ?? '');
  expect(nom, 'nom de l’archive').not.toBeNull();
  return { entrees: lireZip(await r.body()), instance: nom![1] };
}

/** Les instances de la grappe (GET /instances). */
export async function instances(ctx: Ctx): Promise<{ id: string; name: string; nodeName: string; current: boolean }[]> {
  const r = await ctx.get('/api/v1/instances');
  expect(r.status()).toBe(200);
  return (await r.json()).items;
}

/** La fin (100 Ko) d'un journal de chaque instance, mise bout à bout. */
export async function journaux(ctx: Ctx, nom: string): Promise<Map<string, string>> {
  const r = new Map<string, string>();
  for (const i of await instances(ctx)) {
    const c = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=${encodeURIComponent(nom)}&last=102400`);
    expect(c.status(), `${nom} de ${i.name}`).toBe(200);
    r.set(i.name, await c.text());
  }
  return r;
}

/** Les lignes JSON du journal d'audit des deux instances qui contiennent `marque`. */
export async function audit(ctx: Ctx, marque: string) {
  // La fin de 100 Ko d'un journal plus long commence au milieu d'une ligne : cette ligne coupée est écartée (vu à la
  // vérification SECURITE X-014 : JSON.parse en échec quand la marque tombait dans la ligne coupée).
  const entiers = [...(await journaux(ctx, 'audit/audit.log')).values()]
    .map((t) => (new TextEncoder().encode(t).length >= 102400 || !t.startsWith('{') ? t.slice(t.indexOf('\n') + 1) : t));
  return entiers.join('\n').split('\n').filter((l) => l.includes(marque)).map((l) => JSON.parse(l));
}

/** Le contrôle de santé `nom` de chaque instance (GET /health/{id}). */
export async function controle(ctx: Ctx, nom: string) {
  const r: { instance: string; healthy: boolean; message: string | null }[] = [];
  for (const i of await instances(ctx)) {
    const s = await ctx.get(`/api/v1/health/${i.id}`);
    expect(s.status()).toBe(200);
    const c = (await s.json()).checks.find((x: { name: string }) => x.name === nom);
    expect(c, `contrôle « ${nom} » de ${i.name}`).toBeTruthy();
    r.push({ instance: i.name, healthy: c.healthy, message: c.message });
  }
  return r;
}

/** La capacité active d'un type (GET /capabilities). */
export async function capacite(ctx: Ctx, type: string) {
  const items = (await (await ctx.get('/api/v1/capabilities')).json()).items;
  return items.find((c: { typeId: string }) => c.typeId === type);
}

/**
 * La capacité « Public address » est unique ; depuis X-014, la fin du setup la crée (RG-ADMIN-111). Une preuve qui en crée
 * une la retire d'abord, joue, puis la remet telle quelle (adresse, notes, activée ou non), quoi qu'il arrive.
 */
export async function sansAdressePublique(ctx: Ctx, jouer: () => Promise<void>) {
  const items = (await (await ctx.get('/api/v1/capabilities')).json()).items as
    { id: string; typeId: string; enabled: boolean; notes: string | null; properties: Record<string, string> }[];
  const avant = items.find((c) => c.typeId === 'baseurl');
  if (avant) expect((await ctx.delete(`/api/v1/capabilities/${avant.id}`, { headers: ctx.xsrf })).status()).toBe(204);
  try {
    await jouer();
  } finally {
    // Une capacité laissée par une preuve en échec est retirée avant de remettre celle d'avant.
    for (const c of (await (await ctx.get('/api/v1/capabilities')).json()).items as { id: string; typeId: string }[]) {
      if (c.typeId === 'baseurl') await ctx.delete(`/api/v1/capabilities/${c.id}`, { headers: ctx.xsrf });
    }
    if (avant) {
      const r = await ctx.post('/api/v1/capabilities', {
        headers: ctx.xsrf, data: { typeId: 'baseurl', enabled: avant.enabled, notes: avant.notes, properties: avant.properties },
      });
      expect(r.status(), await r.text()).toBe(201);
    }
  }
}
