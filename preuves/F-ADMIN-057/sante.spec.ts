// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-ADMIN-057 : contrôle de santé « Read-only mode » (RG-ADMIN-052) : sain hors gel ; grappe gelée, en attention sur les deux
// instances avec le motif ; sain de nouveau après la levée. Une instance lit les contrôles de l'autre dans leur dernière
// publication (toutes les 15 s, RG-ADMIN-045) : chaque état est relu après 20 s, deux fois. Le gel est toujours levé à la fin.
import { api, expect, test, UTILISATEUR } from '../aide-ecrans';
import { controle } from '../aide-admin';

const attendre = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

test('Santé : détecteur de lecture seule', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  expect((await (await ctx.get('/api/v1/read-only')).json()).frozen).toBe(false);
  expect((await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: 'preuve 057' } })).status()).toBe(200);
  try {
    await attendre(20_000);
    for (let i = 0; i < 2; i++) {
      const gele = await controle(ctx, 'Read-only mode');
      expect(gele).toHaveLength(2);
      for (const c of gele) {
        expect(c.healthy, JSON.stringify(gele)).toBe(false);
        expect(c.message, JSON.stringify(gele)).toMatch(new RegExp(`^Read-only since \\S+, set by ${UTILISATEUR.replace(/\./g, '\\.')}, reason: preuve 057$`));
      }
    }
  } finally {
    expect((await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf })).status()).toBe(200);
  }
  await attendre(20_000);
  for (let i = 0; i < 2; i++) {
    for (const c of await controle(ctx, 'Read-only mode')) expect(c).toMatchObject({ healthy: true, message: null });
  }
  await ctx.dispose();
});
