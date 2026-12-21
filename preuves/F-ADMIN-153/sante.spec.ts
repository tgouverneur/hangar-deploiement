// preuve: seule (état commun de la pile : connexion de l'administrateur : mot de passe, royaumes, accès invité, jetons utilisateur)
// F-ADMIN-153 : contrôle de santé « Initial administrator password » (RG-ADMIN-054) : en attention tant que « admin » garde
// le mot de passe initial (celui de la pile d'essai), sain une fois changé, de nouveau en attention quand il revient. Le mot de
// passe initial est toujours remis à la fin.
import { api, expect, test, MOT_DE_PASSE, UTILISATEUR } from '../aide-ecrans';
import { controle } from '../aide-admin';

async function changer(ctx: Awaited<ReturnType<typeof api>>, actuel: string, nouveau: string) {
  const t = await ctx.post('/api/v1/ui/password-confirmations', { headers: ctx.xsrf, data: { username: 'admin', password: actuel } });
  expect(t.status()).toBe(201);
  const ticket = (await t.json()).ticket;
  const r = await ctx.put('/api/v1/security/account/password', { headers: ctx.xsrf, data: { password: nouveau, ticket } });
  expect(r.status()).toBe(204);
}

test('Santé : mot de passe initial de l’administrateur', async () => {
  test.setTimeout(120_000);
  expect(UTILISATEUR).toBe('admin');
  const ctx = await api();
  const etat = async (sain: boolean) => {
    for (let i = 0; i < 2; i++) {
      const r = await controle(ctx, 'Initial administrator password');
      expect(r).toHaveLength(2);
      for (const c of r) {
        expect(c.healthy, JSON.stringify(r)).toBe(sain);
        expect(c.message).toBe(sain ? null : 'The initial administrator password is still in use. Change it.');
      }
    }
  };
  const attendre = () => new Promise((ok) => setTimeout(ok, 20_000));
  await etat(false);
  const provisoire = `${MOT_DE_PASSE}-provisoire-153`;
  await changer(ctx, MOT_DE_PASSE, provisoire);
  try {
    await attendre();
    await etat(true);
  } finally {
    await changer(ctx, provisoire, MOT_DE_PASSE);
  }
  await attendre();
  await etat(false);
  await ctx.dispose();
});
