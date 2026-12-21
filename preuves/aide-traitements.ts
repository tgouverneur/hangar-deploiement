import { expect } from '@playwright/test';
import { basic, Api } from './aide-depots';
import { unique } from './aide-ecrans';

/**
 * Aides des preuves de TRAITEMENTS (rattrapage C). Une tâche qui dure : « Repository - change storage » (repository.move,
 * annulable, reprise après interruption) sur un dépôt raw rempli de `fichiers` petits fichiers, vers un stockage File créé
 * pour la preuve. Mesuré sur la pile (2026-12-21) : 1 000 fichiers déplacés en 14 s ; l'arrêt est demandé dans les
 * premières secondes. Tout ce qui est créé porte un nom unique et est retiré par `retirer`.
 */
export type Deplacement = { nom: string; tache: string };

export async function deplacementLong(ctx: Api, fichiers = 1000): Promise<Deplacement> {
  const nom = unique('p-stop');
  let r = await ctx.post('/api/v1/storages', { headers: ctx.xsrf, data: { kind: 'file', name: nom, usageAlert: null, file: { path: nom } } });
  expect(r.status(), await r.text()).toBe(201);
  r = await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: { name: nom, format: 'raw', kind: 'hosted', online: true,
    storage: { name: 'default', checkContentType: false }, hosted: { uploadPolicy: 'ALLOW' }, raw: { contentDisposition: 'INLINE' } } });
  expect(r.status(), await r.text()).toBe(201);
  // Le dépôt est servi par toutes les instances en 5 s au plus (D-009).
  await expect(async () => {
    expect((await ctx.put(`/repository/${nom}/essai.txt`, { headers: basic(), data: 'essai' })).status()).toBe(201);
  }).toPass({ timeout: 10_000 });
  for (let debut = 0; debut < fichiers; debut += 25) {
    const lot = Array.from({ length: Math.min(25, fichiers - debut) }, (_, k) => debut + k);
    const codes = await Promise.all(lot.map(async (i) =>
      (await ctx.put(`/repository/${nom}/lot/${Math.floor(i / 100)}/f-${i}.txt`, { headers: basic(), data: `fichier ${i}` })).status()));
    expect(new Set(codes)).toEqual(new Set([201]));
  }
  r = await ctx.post('/api/v1/tasks', { headers: ctx.xsrf, data: { kind: 'repository.move', name: nom, enabled: true,
    properties: { moveRepositoryName: nom, moveTargetBlobstore: nom }, frequency: { kind: 'on-demand', utcOffset: '+00:00' } } });
  expect(r.status(), await r.text()).toBe(201);
  return { nom, tache: (await r.json()).id };
}

/** Lit la tâche jusqu'à ce que `ok` soit vrai (lectures réparties sur les instances par le répartiteur). */
export async function attendreTache(ctx: Api, id: string, ok: (t: any) => boolean, timeout = 60_000) {
  let t: any;
  await expect(async () => {
    t = await (await ctx.get(`/api/v1/tasks/${id}`)).json();
    expect(ok(t), JSON.stringify(t)).toBe(true);
  }).toPass({ timeout, intervals: [250] });
  return t;
}

/**
 * Retire la tâche, le dépôt, puis le stockage (dans cet ordre : un stockage utilisé ne se retire pas), et la tâche système
 * « Remove unreferenced stored files (raw, <stockage>) » que CONTENU programme seul pour le nouveau stockage (RG-CONTENU-113).
 */
export async function retirer(ctx: Api, d: Deplacement) {
  await attendreTache(ctx, d.tache, (t) => !['starting', 'blocked', 'running', 'stopping'].includes(t.state));
  expect((await ctx.delete(`/api/v1/tasks/${d.tache}`, { headers: ctx.xsrf })).status()).toBe(204);
  expect((await ctx.delete(`/api/v1/repositories/${d.nom}`, { headers: ctx.xsrf })).status()).toBe(204);
  await expect(async () => {
    expect((await ctx.delete(`/api/v1/storages/${d.nom}`, { headers: ctx.xsrf })).status()).toBe(204);
  }).toPass({ timeout: 15_000 });
  const systeme = (await (await ctx.get(`/api/v1/tasks?q=${encodeURIComponent(`(raw, ${d.nom})`)}`)).json()).items as { id: string }[];
  for (const t of systeme) await ctx.delete(`/api/v1/tasks/${t.id}`, { headers: ctx.xsrf });
}
