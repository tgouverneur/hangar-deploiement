// F-ADMIN-056 : contrôle de santé « Processors » (RG-ADMIN-051) : nombre de processeurs utilisables par l'instance, sain à
// partir de 4, sinon en attention avec le conseil ; le verdict suit le nombre annoncé.
import { api, expect, test } from '../aide-ecrans';
import { controle } from '../aide-admin';

test('Santé : processeurs disponibles', async () => {
  const ctx = await api();
  for (const c of await controle(ctx, 'Processors')) {
    const m = /^This instance can use (\d+) processors\./.exec(c.message ?? '');
    expect(m, c.instance).not.toBeNull();
    const n = Number(m![1]);
    expect(c.healthy).toBe(n >= 4);
    if (n < 4) expect(c.message).toContain('At least 4 are recommended.');
  }
  await ctx.dispose();
});
