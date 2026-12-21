// preuve: seule (état commun de la pile : capacité « Page banners » changée, retirée, puis remise comme au départ)
// F-COQUILLE-048 (même parcours que F-COQUILLE-021) : bandeaux de page (RG-COQUILLE-070 à RG-COQUILLE-072, Q-COQUILLE-002 ; C35, C36, C10).
// Capacité « Page banners » (celle de la démonstration, sinon créée) changée par l'API d'ADMIN : haut « <b>Preuve</b> <img src="$baseUrl/logo.svg"><script>…</script> »,
// bas activé : sur Home, texte en gras, image à l'adresse de Hangar, aucun script exécuté ; pas de bandeau sur « Sign in » ;
// capacité supprimée : les bandeaux disparaissent de la page ouverte (état relu) ; celle du départ est remise.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Bandeaux : HTML nettoyé, $baseUrl remplacé, absents de Sign in, retirés avec la capacité', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const trouvee = ((await (await ctx.get('/api/v1/capabilities')).json()).items as { id: string; typeId: string }[])
    .find((c) => c.typeId === 'page-banners');
  const depart = trouvee ? await (await ctx.get(`/api/v1/capabilities/${trouvee.id}`)).json() : null;
  const proprietes = {
    showTopBanner: 'true', topBannerHtml: '<b>Preuve haut</b> <img src="$baseUrl/logo.svg" alt="logo"><script>window.__bandeau = 1</script>',
    showBottomBanner: 'true', bottomBannerHtml: '<i>Preuve bas</i><img src=x onerror="window.__bandeau = 2">' };
  let id = depart?.id as string | undefined;
  if (id) {
    expect((await ctx.put(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf, data: { enabled: true, notes: depart.notes, properties: proprietes } })).status()).toBe(200);
  } else {
    const r = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'page-banners', notes: null, properties: proprietes } });
    expect(r.status(), await r.text()).toBe(201);
    id = (await r.json()).id;
  }
  try {
    await new Promise((ok) => setTimeout(ok, 5500));
    await page.goto('/signin');
    await expect(page.locator('.app-banner')).toHaveCount(0);
    await connecter(page);
    const haut = page.locator('.app-banner--top');
    await expect(haut.locator('b')).toHaveText('Preuve haut');
    const src = await haut.locator('img').getAttribute('src');
    expect(src).not.toContain('$baseUrl');
    expect(src).toMatch(/\/logo\.svg$/);
    await expect(haut.locator('script')).toHaveCount(0);
    await expect(page.locator('.app-banner--bottom i')).toHaveText('Preuve bas');
    await expect(page.locator('.app-banner--bottom img[onerror]')).toHaveCount(0);
    expect(await page.evaluate(() => (window as unknown as { __bandeau?: number }).__bandeau)).toBeUndefined();
    expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
    id = undefined;
    await expect(page.locator('.app-banner')).toHaveCount(0, { timeout: 15_000 });
  } finally {
    if (id) await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf });
    if (depart) {
      const r = await ctx.post('/api/v1/capabilities', { headers: ctx.xsrf, data: { typeId: 'page-banners', notes: depart.notes, properties: depart.properties } });
      expect(r.status(), await r.text()).toBe(201);
    }
    await ctx.dispose();
  }
});
