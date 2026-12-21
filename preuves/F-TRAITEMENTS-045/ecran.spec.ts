// preuve: seule (état commun de la pile : gel de la grappe en lecture seule)
// F-TRAITEMENTS-045 : messages d'erreur du serveur rendus aux écrans tels que le contrat les écrit (RG-TRAITEMENTS-069),
// sur la pile, sur le modèle du parcours e2e « server errors are shown as the contract wrote them » de hangar-frontend :
// grappe gelée (503 server.read-only), l'enregistrement d'une tâche est refusé avec le texte du contrat, le formulaire garde
// la saisie, aucun « saved » ; la suppression, au clavier, est refusée de même et la tâche reste sur sa page. Puis le gel
// est levé et l'enregistrement passe. Une erreur 500 (server.error) n'est pas provoquable sur la pile : parcours e2e contre
// le faux serveur et ErreursApiTest (serveur). Les seuls messages de console admis en plus des refus ordinaires sont les 503.
import { test as base } from '@playwright/test';
import { api, connecter, expect, unique } from '../aide-ecrans';

const test = base.extend<{ erreurs: string[] }>({
  erreurs: [
    async ({ page }, use) => {
      const liste: string[] = [];
      page.on('pageerror', (e) => liste.push(e.message));
      page.on('console', (m) => m.type() === 'error' && !/status of (400|401|403|404|409|501|503)/.test(m.text()) && liste.push(m.text()));
      await use(liste);
      expect(liste).toEqual([]);
    },
    { auto: true },
  ],
});

const GEL = 'The server is in read-only mode; changes are refused for now.';
const pause = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

test('Erreurs du serveur : gel refusé à l’enregistrement et à la suppression, saisie gardée', async ({ page }) => {
  test.setTimeout(90_000);
  const ctx = await api();
  const nom = unique('preuve-045');
  const cree = await ctx.post('/api/v1/tasks', { headers: ctx.xsrf, data: {
    kind: 'blobstore.metrics.reconcile', name: nom, enabled: true, properties: { blobstoreName: 'default' },
    frequency: { kind: 'on-demand', utcOffset: '+00:00' } } });
  expect(cree.status(), await cree.text()).toBe(201);
  const id = (await cree.json()).id;
  let gele = false;
  try {
    await connecter(page);
    await page.goto(`/operations/tasks/${id}`);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText(nom);

    expect((await ctx.post('/api/v1/read-only/freeze', { headers: ctx.xsrf, data: { reason: 'preuve F-TRAITEMENTS-045' } })).status()).toBe(200);
    gele = true;
    await pause(5500); // vu par les deux instances en 5 s au plus (D-009)

    await page.getByRole('tab', { name: 'Settings' }).click();
    await page.getByLabel('Name of the task').fill(`${nom}-gel`);
    await page.getByRole('button', { name: 'Save' }).click();
    await expect(page.getByText(GEL).first()).toBeVisible();
    await expect(page.getByLabel('Name of the task')).toHaveValue(`${nom}-gel`);
    await expect(page.locator('hds-alert.app-notice', { hasText: 'has been saved.' })).toHaveCount(0);

    await page.getByRole('button', { name: 'Remove task' }).focus();
    await page.keyboard.press('Enter');
    await page.getByRole('alertdialog').getByRole('button', { name: 'Delete' }).focus();
    await page.keyboard.press('Enter');
    await expect(page.getByText(GEL).first()).toBeVisible();
    await expect(page).toHaveURL(new RegExp(`/operations/tasks/${id}$`));
    expect((await (await ctx.get(`/api/v1/tasks/${id}`)).json()).name).toBe(nom);

    expect((await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf })).status()).toBe(200);
    gele = false;
    await pause(5500);
    await page.reload();
    await page.getByRole('tab', { name: 'Settings' }).click();
    await page.getByLabel('Name of the task').fill(`${nom}-b`);
    await page.getByRole('button', { name: 'Save' }).click();
    await expect(page.locator('hds-alert.app-notice')).toContainText('has been saved.');
    expect((await (await ctx.get(`/api/v1/tasks/${id}`)).json()).name).toBe(`${nom}-b`);
  } finally {
    if (gele) {
      await ctx.post('/api/v1/read-only/release', { headers: ctx.xsrf });
      await pause(5500);
    }
    expect((await ctx.delete(`/api/v1/tasks/${id}`, { headers: ctx.xsrf })).status()).toBe(204);
    await ctx.dispose();
  }
});
