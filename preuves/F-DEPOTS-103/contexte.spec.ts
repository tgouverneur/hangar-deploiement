// F-DEPOTS-103 (RG-DEPOTS-100) : chaque appel sortant garde sa durée et une description de la requête, attachées à la requête
// (aucun état partagé entre instances), et les écrit au journal sortant de l'instance qui l'a fait : une réussite donne
// « GET <adresse> <statut> <n> ms (repository <dépôt>) <nœud> », un échec « GET <adresse> failed after <n> ms: <cause> <nœud> »,
// jamais « null » (rattrapage F). Un dépôt proxy lit un dépôt hosted de la pile (http://backend-1:8080) ; un second vise un port
// fermé (http://backend-1:1). Les lectures passent par le répartiteur : chaque ligne est cherchée dans le journal des deux
// instances. Vérification DEPOTS (rattrapage F, 2026-12-22).
import { api, expect, test, unique } from '../aide-ecrans';
import { UTILISATEUR, MOT_DE_PASSE } from '../aide-ecrans';

test('Contexte des requêtes sortantes dans le journal de chaque instance', async () => {
  const ctx = await api();
  const h = unique('preuve-ctx-h');
  const p = unique('preuve-ctx-p');
  const f = unique('preuve-ctx-f');
  const auth = { Authorization: 'Basic ' + Buffer.from(`${UTILISATEUR}:${MOT_DE_PASSE}`).toString('base64') };
  const proxy = (nom: string, adresse: string) => ({
    name: nom, format: 'raw', kind: 'proxy', online: true, storage: { name: 'default', checkContentType: false },
    proxy: { remoteUrl: adresse, componentMaxAgeMinutes: 1440, metadataMaxAgeMinutes: 1440 },
    negativeCache: { enabled: false, ttlMinutes: 1440 },
    httpClient: { blocked: false, autoBlock: false, connection: { retries: 0, timeoutSeconds: 5, circularRedirects: false, cookies: false,
      useTrustStore: false },
      authentication: { type: 'username', username: UTILISATEUR, password: MOT_DE_PASSE } },
    raw: { contentDisposition: 'INLINE' } });
  expect((await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: {
    name: h, format: 'raw', kind: 'hosted', online: true, storage: { name: 'default', checkContentType: false },
    hosted: { uploadPolicy: 'ALLOW' }, raw: { contentDisposition: 'INLINE' } } })).status()).toBe(201);
  expect((await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: proxy(p, `http://backend-1:8080/repository/${h}/`) })).status()).toBe(201);
  expect((await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: proxy(f, 'http://backend-1:1/') })).status()).toBe(201);
  expect((await ctx.put(`/repository/${h}/ctx.txt`, { headers: auth, data: 'contexte' })).status()).toBe(201);

  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string; name: string }[];
  expect(instances).toHaveLength(2);
  const lignes = async (cherche: string) => {
    const vues: { nom: string; ligne: string }[] = [];
    for (const i of instances) {
      const c = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=outbound-request.log&last=102400`);
      expect(c.status()).toBe(200);
      for (const l of (await c.text()).split('\n')) if (l.includes(cherche)) vues.push({ nom: i.name, ligne: l });
    }
    return vues;
  };

  expect((await ctx.get(`/repository/${p}/ctx.txt`, { headers: auth })).status()).toBe(200);
  let ok: { nom: string; ligne: string }[] = [];
  for (let n = 0; n < 20 && !ok.length; n++) {
    ok = await lignes(`/repository/${h}/ctx.txt `);
    if (!ok.length) await new Promise((r) => setTimeout(r, 250));
  }
  expect(ok.length).toBeGreaterThan(0);
  for (const { nom, ligne } of ok) {
    expect(ligne).toMatch(new RegExp(`^GET http://backend-1:8080/repository/${h}/ctx\\.txt 200 \\d+ ms \\(repository ${p}\\) ${nom}$`));
  }

  // Port fermé : l'échec est écrit avec sa cause, jamais « null ».
  const r = await ctx.get(`/repository/${f}/absent-${f}.txt`, { headers: auth });
  expect(r.status()).not.toBe(200);
  let ko: { nom: string; ligne: string }[] = [];
  for (let n = 0; n < 20 && !ko.length; n++) {
    ko = await lignes(`http://backend-1:1/absent-${f}.txt `);
    if (!ko.length) await new Promise((r2) => setTimeout(r2, 250));
  }
  expect(ko.length).toBeGreaterThan(0);
  for (const { nom, ligne } of ko) {
    expect(ligne).toMatch(new RegExp(`^GET http://backend-1:1/absent-${f}\\.txt failed after \\d+ ms: \\S.* ${nom}$`));
    expect(ligne).not.toMatch(/ms: null /);
  }

  for (const n of [p, f, h]) expect((await ctx.delete(`/api/v1/repositories/${n}`, { headers: ctx.xsrf })).status()).toBe(204);
  await ctx.dispose();
});
