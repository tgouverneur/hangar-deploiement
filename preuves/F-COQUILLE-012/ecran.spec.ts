// preuve: seule (état commun de la pile : capacité « Interface settings » changée puis remise)
// F-COQUILLE-012 : « Interface settings » (RG-COQUILLE-027, RG-COQUILLE-030, RG-COQUILLE-048 ; C20, C28) : titre « Hangar
// preuve » → onglet « Browse - Hangar preuve » ; capacité désactivée → valeurs par défaut et titre vide, onglet « Browse - Hangar » ;
// réactivée et remise telle qu'au départ.
import { api, connecter, expect, test } from '../aide-ecrans';

test('Interface settings : titre de l’onglet, valeurs par défaut quand elle est désactivée', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const cap = ((await (await ctx.get('/api/v1/capabilities')).json()).items as { id: string; typeId: string }[])
    .find((c) => c.typeId === 'ui-settings')!;
  const d = await (await ctx.get(`/api/v1/capabilities/${cap.id}`)).json();
  const depart = { enabled: d.enabled, notes: d.notes, properties: d.properties };
  const mettre = async (corps: unknown) =>
    expect((await ctx.put(`/api/v1/capabilities/${cap.id}`, { headers: ctx.xsrf, data: corps })).status()).toBe(200);
  try {
    await mettre({ ...depart, properties: { ...depart.properties, title: 'Hangar preuve' } });
    await new Promise((ok) => setTimeout(ok, 5500));
    await connecter(page);
    await page.goto('/browse');
    await expect(page).toHaveTitle('Browse - Hangar preuve');
    await mettre({ ...depart, enabled: false, properties: { ...depart.properties, title: 'Hangar preuve' } });
    await new Promise((ok) => setTimeout(ok, 5500));
    const etat = await (await ctx.get('/api/v1/ui/state')).json();
    // RG-COQUILLE-030 : désactivée, valeurs par défaut et titre vide ; l'écran retombe alors sur « Hangar ».
    expect(etat.values.uiSettings.title).toBe('');
    expect(etat.values.uiSettings.inactivityTimeout).toBe(30);
    await page.reload();
    await expect(page).toHaveTitle('Browse - Hangar');
  } finally {
    await mettre(depart);
    await ctx.dispose();
  }
});
