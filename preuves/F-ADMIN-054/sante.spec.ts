// F-ADMIN-054 : contrôle de santé « Encryption key » (RG-ADMIN-049) : Hangar n'a pas de clé par défaut ; sur chaque instance,
// sain, avec l'identifiant de la clé des secrets, le même pour les deux instances (une seule clé pour la grappe).
import { api, expect, test } from '../aide-ecrans';
import { controle } from '../aide-admin';

test('Santé : clé de chiffrement des secrets', async () => {
  const ctx = await api();
  const r = await controle(ctx, 'Encryption key');
  expect(r).toHaveLength(2);
  for (const c of r) {
    expect(c.healthy).toBe(true);
    // Identifiant de la clé active : celui du fichier de clés (k1 dans la pile, RG-SECURITE-122), ou l'empreinte d'une clé seule.
    expect(c.message).toMatch(/^Secrets are encrypted with key [A-Za-z0-9._-]+\.$/);
  }
  expect(r[0].message).toBe(r[1].message);
  await ctx.dispose();
});
