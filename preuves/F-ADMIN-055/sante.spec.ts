// F-ADMIN-055 : contrôle de santé « Re-encryption » (RG-ADMIN-050) : une seule clé en usage, aucun rechiffrement à faire ;
// sain sur chaque instance.
import { api, expect, test } from '../aide-ecrans';
import { controle } from '../aide-admin';

test('Santé : rechiffrement requis ?', async () => {
  const ctx = await api();
  const r = await controle(ctx, 'Re-encryption');
  expect(r).toHaveLength(2);
  for (const c of r) expect(c).toMatchObject({ healthy: true, message: 'All secrets use the same key.' });
  await ctx.dispose();
});
