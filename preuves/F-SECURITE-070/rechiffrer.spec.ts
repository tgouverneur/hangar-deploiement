// preuve: seule (clé active de la grappe changée puis remise ; contrôle d'état « Re-encryption » lu sur les deux instances)
// F-SECURITE-070, F-SECURITE-102, F-SECURITE-088, F-SECURITE-101 (RG-SECURITE-122 à 125, RG-SECURITE-097, RG-ADMIN-050) :
// fichier de clés de la pile (k1 active, k2 ; outils/installer.sh). Clé absente du fichier : 400. Rechiffrement avec k2 :
// 202 et l'identifiant de la tâche ; une seconde demande pendant la tâche : 409. Puis retour à k1 (202 dès que la tâche
// k2 est finie), et encore k1 (la tâche k1 est finie) : ensuite, sur les deux instances, une seule clé en usage.
import { api, expect, test } from '../aide-ecrans';
import { controle } from '../aide-admin';

const CHEMIN = '/api/v1/security/secrets/re-encryption';

test('Rechiffrer les secrets avec une autre clé du fichier, puis revenir à k1', async () => {
  test.setTimeout(420_000);
  const ctx = await api();
  const soumettre = (cle: string) => ctx.post(CHEMIN, { headers: ctx.xsrf, data: { keyId: cle } });

  let r = await soumettre('k9');
  expect(r.status()).toBe(400);
  expect((await r.json()).errors).toEqual([
    { field: 'keyId', code: 'securite.secrets.key-id.unknown', message: 'Key k9 is not in the key file.' },
  ]);

  // k2 : soumise dès qu'aucune autre tâche de rechiffrement n'existe.
  await expect.poll(async () => (await soumettre('k2')).status(), { timeout: 120_000, intervals: [1000] }).toBe(202);
  r = await soumettre('k2');
  expect(r.status()).toBe(409);
  expect(await r.json()).toMatchObject({ code: 'securite.secrets.re-encryption-running',
    detail: 'A re-encryption is already in progress.' });

  // Retour à k1 : accepté une fois la tâche k2 finie ; puis une dernière (sans rien à faire) attend la fin de la tâche k1.
  let id = '';
  await expect.poll(async () => {
    const s = await soumettre('k1');
    if (s.status() === 202) id = (await s.json()).taskId;
    return s.status();
  }, { timeout: 120_000, intervals: [1000] }).toBe(202);
  expect(id).toMatch(/^[0-9a-f-]{36}$/);
  await expect.poll(async () => (await soumettre('k1')).status(), { timeout: 120_000, intervals: [1000] }).toBe(202);
  // La tâche masquée n'apparaît ni dans la liste des tâches ni parmi les types créables (RG-TRAITEMENTS-002).
  expect(await (await ctx.get('/api/v1/tasks?size=100')).text()).not.toContain(id);
  expect(await (await ctx.get('/api/v1/task-kinds?size=100')).text()).not.toContain('security.secrets.re-encrypt');

  // Les résultats des contrôles sont republiés toutes les 15 s par chaque instance.
  await expect.poll(async () => (await controle(ctx, 'Re-encryption')).map((c) => c.message),
    { timeout: 120_000, intervals: [3000] }).toEqual(['All secrets use the same key.', 'All secrets use the same key.']);
  await ctx.dispose();
});
