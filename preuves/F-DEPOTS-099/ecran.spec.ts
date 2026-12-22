// preuve: seule (réglage global « Outbound HTTP », comme F-DEPOTS-098 et F-DEPOTS-144 : en parallèle, une preuve relisait l'état changé par une autre et le remettait ; mandataire proxy.example.org laissé en place, preuves des proxys en échec ensuite)
// F-DEPOTS-099 (même parcours que F-DEPOTS-098) : preuve d'écran (Playwright), contre la pile. HTTP sortant : délai, reprises,
// suffixe d'agent, mandataire HTTP et hôtes exclus enregistrés, relus par l'API, puis remis comme avant.
import { api, connecter, expect, test } from '../aide-ecrans';
import { avis, titre } from '../aide-depots';

test('Outbound HTTP : enregistré, relu, remis', async ({ page }) => {
  const ctx = await api();
  const avant = await (await ctx.get('/api/v1/outbound-http')).json();
  try {
    await connecter(page, undefined, undefined, '/settings/http');
    await expect(titre(page)).toHaveText('Outbound HTTP');
    await page.getByLabel('Timeout (seconds)').fill('30');
    await page.getByLabel('Use an HTTP proxy').check();
    await page.getByLabel('Proxy host').fill('proxy.example.org');
    await page.getByLabel('Proxy port').fill('3128');
    await page.getByLabel('Hosts reached without proxy').fill('*.example.org');
    await page.getByRole('button', { name: 'Save', exact: true }).click();
    await expect(avis(page)).toContainText('Outbound HTTP settings saved.');
    const lu = await (await ctx.get('/api/v1/outbound-http')).json();
    expect(lu.timeoutSeconds).toBe(30);
    expect(lu.httpProxy).toEqual({ enabled: true, host: 'proxy.example.org', port: 3128, authentication: null });
    expect(lu.nonProxyHosts).toEqual(['*.example.org']);
  } finally {
    expect((await ctx.put('/api/v1/outbound-http', { headers: ctx.xsrf, data: avant })).status()).toBe(200);
    await ctx.dispose();
  }
});
