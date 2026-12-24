// F-SOCLE-034 (RG-SOCLE-069, RG-SOCLE-074, Q-SOCLE-006) : chaque requête sortante d'un dépôt proxy est écrite, message seul
// suivi du nom du nœud, dans outbound-request.log de l'instance qui l'a faite. Un dépôt proxy lit un dépôt hosted de la pile
// (http://backend-1:8080) ; les lectures passent par le répartiteur jusqu'à ce que les deux instances aient fait au moins une
// requête sortante ; chaque ligne porte le nom de son instance, jamais celui de l'autre. Vérification SOCLE (rattrapage F,
// 2026-12-22). Le répartiteur tourne sans affinité (tourniquet) : un tour de quatre requêtes (envoi, lecture, deux journaux)
// envoyait toujours la lecture à la même instance quand rien d'autre ne passait (rejeu sur pile neuve, finitions 0.1.0) ;
// une requête de plus, un tour sur deux, fait alterner l'instance qui lit.
import { api, expect, test, unique } from '../aide-ecrans';
import { UTILISATEUR, MOT_DE_PASSE } from '../aide-ecrans';

test('Journal des requêtes sortantes de chaque instance', async () => {
  const ctx = await api();
  const h = unique('preuve-sortant-h');
  const p = unique('preuve-sortant-p');
  const auth = { Authorization: 'Basic ' + Buffer.from(`${UTILISATEUR}:${MOT_DE_PASSE}`).toString('base64') };
  expect((await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: {
    name: h, format: 'raw', kind: 'hosted', online: true, storage: { name: 'default', checkContentType: false },
    hosted: { uploadPolicy: 'ALLOW' }, raw: { contentDisposition: 'INLINE' } } })).status()).toBe(201);
  expect((await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: {
    name: p, format: 'raw', kind: 'proxy', online: true, storage: { name: 'default', checkContentType: false },
    proxy: { remoteUrl: `http://backend-1:8080/repository/${h}/`, componentMaxAgeMinutes: 1440, metadataMaxAgeMinutes: 1440 },
    negativeCache: { enabled: false, ttlMinutes: 1440 },
    httpClient: { blocked: false, autoBlock: false, authentication: { type: 'username', username: UTILISATEUR, password: MOT_DE_PASSE } },
    raw: { contentDisposition: 'INLINE' } } })).status()).toBe(201);
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string; name: string }[];
  expect(instances).toHaveLength(2);
  const vus = new Map<string, string[]>();
  for (let n = 0; n < 24 && vus.size < 2; n++) {
    const f = `f${n}.txt`;
    if (n % 2) expect((await ctx.get('/api/v1/session')).status()).toBe(200);
    expect((await ctx.put(`/repository/${h}/${f}`, { headers: auth, data: `sortant ${n}` })).status()).toBe(201);
    const r = await ctx.get(`/repository/${p}/${f}`, { headers: auth });
    expect(r.status()).toBe(200);
    for (const i of instances) {
      const c = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=outbound-request.log&last=102400`);
      expect(c.status()).toBe(200);
      const lignes = (await c.text()).split('\n').filter((l) => l.includes(`/repository/${h}/`));
      if (lignes.length) vus.set(i.name, lignes);
    }
  }
  expect([...vus.keys()].sort()).toEqual(instances.map((i) => i.name).sort());
  for (const [nom, lignes] of vus) {
    const autre = instances.find((i) => i.name !== nom)!.name;
    for (const l of lignes) {
      expect(l).toMatch(new RegExp(`^GET http://backend-1:8080/repository/${h}/f\\d+\\.txt 200 \\d+ ms \\(repository ${p}\\) ${nom}$`));
      expect(l.endsWith(` ${autre}`)).toBe(false);
    }
  }
  expect((await ctx.delete(`/api/v1/repositories/${p}`, { headers: ctx.xsrf })).status()).toBe(204);
  expect((await ctx.delete(`/api/v1/repositories/${h}`, { headers: ctx.xsrf })).status()).toBe(204);
  await ctx.dispose();
});
