// F-ADMIN-149 : cache du rapport d'informations système (RG-ADMIN-062, choix de l'équipe : ni cache ni paramètre, sans effet
// observable dans l'origine) : le rapport d'une instance est recalculé à chaque appel (heure du système différente).
import { api, expect, test } from '../aide-ecrans';
import { instances } from '../aide-admin';

test('Informations système : recalculées à chaque appel', async () => {
  const ctx = await api();
  for (const i of await instances(ctx)) {
    const lire = async () => {
      const r = await ctx.get(`/api/v1/system-information/instances/${i.id}`);
      expect(r.status()).toBe(200);
      return JSON.stringify((await r.json())['system-time']);
    };
    const a = await lire();
    await new Promise((ok) => setTimeout(ok, 1100));
    const b = await lire();
    expect(a).not.toBe('undefined');
    expect(b).not.toBe(a);
  }
  await ctx.dispose();
});
