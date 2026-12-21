// preuve: seule (compte les requêtes de toute la grappe : une autre preuve en même temps fausserait le compte)
// F-COQUILLE-052 : ce que compte le centre d'usage pour le client docker (RG-COQUILLE-104, Q-COQUILLE-005, choix de l'équipe
// de ecarts.md ; C66). Sur le port propre d'un dépôt docker hosted : docker push d'une image d'une couche (2 couches et 1
// manifeste envoyés en entier : 3 ; ouvertures d'envoi en 202 : 0), puis docker pull (manifeste, couche, étiquettes : 3) ;
// la sonde /v2/ : 0 ; la liste des dépôts par l'API : 0. « Busiest month (12 months) » augmente de 6 ; Home
// montre le chiffre lu par l'API.
import { request } from '@playwright/test';
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { basic, supprimer } from '../aide-depots';
import { hosted, pousserDocker } from '../aide-formats';

test('Centre d’usage : docker push et pull comptés, sonde et API non', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = await hosted(ctx, unique('usage-docker'), 'docker');
  try {
    const mois = async () => {
      const u = await (await ctx.get('/api/v1/ui/usage')).json();
      return u.busiestMonth as { month: string; requests: number } | null;
    };
    const ceMois = new Date().toISOString().slice(0, 7);
    const avant = await mois();
    // Le mois le plus chargé est le mois courant sur une pile d'essai ; sinon la preuve ne peut rien conclure.
    expect(avant === null || avant.month === ceMois, `mois le plus chargé : ${avant?.month}`).toBe(true);
    const digest = await pousserDocker(ctx, nom, 'preuve/usage', '1.0');
    const conf = await (await ctx.get(`/api/v1/repositories/${nom}`)).json();
    const port = Number(process.env['HANGAR_PORT_DOCKER_DEBUT'] ?? '18000') + Number(conf.docker.port) - 18000;
    const d = await request.newContext({ baseURL: `http://127.0.0.1:${port}`, extraHTTPHeaders: basic() });
    expect((await d.get('/v2/')).status()).toBe(200);
    const m = await d.get('/v2/preuve/usage/manifests/1.0', { headers: { Accept: 'application/vnd.docker.distribution.manifest.v2+json' } });
    expect(m.status()).toBe(200);
    expect((await d.get(`/v2/preuve/usage/blobs/${digest}`)).status()).toBe(200);
    expect((await (await d.get('/v2/preuve/usage/tags/list')).json()).tags).toEqual(['1.0']);
    await d.dispose();
    expect((await ctx.get('/api/v1/repositories')).status()).toBe(200);
    const apres = await mois();
    expect(apres?.month).toBe(ceMois);
    expect(apres!.requests - (avant?.requests ?? 0)).toBe(6);

    await connecter(page);
    const cadre = page.getByRole('region', { name: 'Usage' });
    await expect(cadre).toBeVisible();
    await expect(cadre.getByText('Busiest month (12 months)')).toBeVisible();
    await expect(cadre.locator('dd.hds-h2').nth(2)).toHaveText(new Intl.NumberFormat('en-US').format(apres!.requests));
  } finally {
    await supprimer(ctx, `/api/v1/repositories/${nom}`);
    await ctx.dispose();
  }
});
