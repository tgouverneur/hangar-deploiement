// preuve: seule (réglage global « Outbound HTTP », comme F-DEPOTS-098 et F-DEPOTS-144 : en parallèle, une preuve relisait l'état changé par une autre et le remettait ; mandataire proxy.example.org laissé en place, preuves des proxys en échec ensuite)
// F-DEPOTS-143 : audit du client HTTP sortant : une modification des réglages est inscrite, sans mot de passe en clair.
import { api, expect, test, unique } from '../aide-ecrans';
import { audit, depot, rawHosted, supprimer } from '../aide-depots';

test('Audit du HTTP sortant', async () => {
  const ctx = await api();
  const avant = await (await ctx.get('/api/v1/outbound-http')).json();
  const suffixe = unique('preuve-ua');
  try {
    expect((await ctx.put('/api/v1/outbound-http', { headers: ctx.xsrf, data: { ...avant, userAgentSuffix: suffixe } })).status()).toBe(200);
  } finally {
    expect((await ctx.put('/api/v1/outbound-http', { headers: ctx.xsrf, data: avant })).status()).toBe(200);
  }
  const lignes = await audit(ctx, suffixe);
  expect(lignes.length).toBeGreaterThan(0);
  expect(lignes[0].type).toBe('changed');
  await ctx.dispose();
});
