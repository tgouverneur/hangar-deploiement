// F-SOCLE-046 : règle unique d'adresse web à l'écran (RG-SOCLE-099, Q-TRV-004 ; cas R55), dans deux écrans de modules
// différents : « Remote address » d'un nouveau dépôt raw proxy (DEPOTS) et « Address » d'une nouvelle capacité « Global
// webhook » (ADMIN, champs décrits par le serveur). ftp://repo.example.org et https://repo.example.org:0 : « Enter a web
// address such as https://repo.example.org » sous le champ, rien créé ; http://[2001:db8::1]:8081/repo et
// https://my_repo.example.org/ : aucun message, dépôt et capacité créés par l'écran (relus par l'API, puis supprimés).
// Vérification SOCLE, étape 7 (2026-12-22).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { avis, liste, supprimer, titre } from '../aide-depots';

const MESSAGE = 'Enter a web address such as https://repo.example.org';
const REFUSEES = ['ftp://repo.example.org', 'https://repo.example.org:0'];
const ACCEPTEES = ['http://[2001:db8::1]:8081/repo', 'https://my_repo.example.org/'];

test('Adresse web : une seule règle, écran des dépôts et écran des capacités', async ({ page }) => {
  test.setTimeout(120_000);
  const ctx = await api();
  await connecter(page);

  // Dépôt raw proxy.
  for (const adresse of [...REFUSEES, ...ACCEPTEES]) {
    const nom = unique('preuve-r55-ecran');
    await page.goto('/admin/repositories/new');
    await expect(titre(page)).toHaveText('Choose a format and kind');
    await page.getByRole('link', { name: /^raw \(proxy\)/ }).click();
    await expect(titre(page)).toHaveText('New raw proxy repository');
    await page.getByRole('textbox', { name: 'Name', exact: true }).fill(nom);
    await liste(page, 'storageName').selectOption('default');
    const champ = page.locator('hds-text-field[name="remoteUrl"]');
    await page.getByLabel('Remote address').fill(adresse);
    if (REFUSEES.includes(adresse)) {
      await expect(champ.getByText(MESSAGE)).toBeVisible();
      await page.getByRole('button', { name: 'Create', exact: true }).click();
      await expect(champ.getByText(MESSAGE)).toBeVisible();
      await expect(page).toHaveURL(/\/admin\/repositories\/new/);
      expect((await ctx.get(`/api/v1/repositories/${nom}`)).status(), adresse).toBe(404);
    } else {
      await expect(champ.getByText(MESSAGE)).toHaveCount(0);
      await page.getByRole('button', { name: 'Create', exact: true }).click();
      await expect(page).toHaveURL(/\/admin\/repositories$/);
      await expect(avis(page)).toContainText(`Repository ${nom} created.`);
      const r = await ctx.get(`/api/v1/repositories/${nom}`);
      expect(r.status(), adresse).toBe(200);
      expect((await r.json()).proxy.remoteUrl.startsWith(adresse), adresse).toBe(true);
      await supprimer(ctx, `/api/v1/repositories/${nom}`);
      expect((await ctx.get(`/api/v1/repositories/${nom}`)).status()).toBe(404);
    }
  }

  // Capacité « Global webhook » (champs décrits par le serveur) : chaque adresse dans un formulaire neuf, « Create ».
  for (const adresse of [...REFUSEES, ...ACCEPTEES]) {
    await page.goto('/settings/capabilities/new');
    await page.locator('hds-select[name="typeId"] select').selectOption({ label: 'Global webhook' });
    const champ = page.locator('hds-text-field').filter({ has: page.getByRole('textbox', { name: 'Address' }) });
    await page.getByRole('group', { name: 'Events' }).getByRole('checkbox', { name: 'repository' }).check();
    await champ.getByRole('textbox').fill(adresse);
    await page.locator('form').getByRole('button', { name: /^Create/ }).click();
    if (REFUSEES.includes(adresse)) {
      await expect(champ.getByText(MESSAGE)).toBeVisible();
      await expect(page).toHaveURL(/\/settings\/capabilities\/new$/);
    } else {
      await expect(page).not.toHaveURL(/\/new$/);
      await expect(page).toHaveURL(/\/settings\/capabilities\/[^/]+$/);
      const id = page.url().split('/').pop()!;
      const lu = await ctx.get(`/api/v1/capabilities/${id}`);
      expect(lu.status(), adresse).toBe(200);
      expect((await lu.json()).properties.url, adresse).toBe(adresse);
      expect((await ctx.delete(`/api/v1/capabilities/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
    }
  }
  await ctx.dispose();
});
