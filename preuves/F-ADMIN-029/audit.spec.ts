// preuve: seule (état commun de la pile : capacités uniques de la grappe : adresse publique, audit, assistant)
// F-ADMIN-029 : capacité « Audit trail » (RG-ADMIN-027) : coupée, une modification n'est inscrite dans le journal d'audit
// d'aucune instance ; remise, la modification suivante l'est. La capacité est toujours remise active à la fin.
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, capacite } from '../aide-admin';

test('Audit : la capacité coupe et remet la journalisation', async () => {
  test.setTimeout(60_000);
  const ctx = await api();
  const cap = await capacite(ctx, 'audit');
  expect(cap?.enabled).toBe(true);
  const niveau = async (nom: string) => expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf,
    data: { name: nom, level: 'DEBUG' } })).status()).toBe(200);
  const coupe = unique('com.example.audit-coupe');
  const remis = unique('com.example.audit-remis');
  expect((await ctx.put(`/api/v1/capabilities/${cap.id}`, { headers: ctx.xsrf, data: { enabled: false, properties: {} } })).status()).toBe(200);
  try {
    expect((await capacite(ctx, 'audit')).state).not.toBe('active');
    await niveau(coupe);
  } finally {
    expect((await ctx.put(`/api/v1/capabilities/${cap.id}`, { headers: ctx.xsrf, data: { enabled: true, properties: {} } })).status()).toBe(200);
  }
  expect((await capacite(ctx, 'audit')).state).toBe('active');
  await niveau(remis);
  await expect.poll(async () => (await audit(ctx, remis)).length, { timeout: 10_000 }).toBeGreaterThan(0);
  expect(await audit(ctx, coupe)).toEqual([]);
  for (const n of [coupe, remis]) await ctx.delete(`/api/v1/log-levels/${n}`, { headers: ctx.xsrf });
  await ctx.dispose();
});
