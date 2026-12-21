// F-COQUILLE-029 : copier (RG-COQUILLE-081) depuis « How to use » d'un composant : le navigateur permet le presse-papiers →
// « Snippet copied », le texte y est ; il le refuse → fenêtre « Press Ctrl+C to copy, then Enter » avec le texte sélectionné,
// fermée par Entrée.
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, envoiMaven, mavenHosted, supprimer } from '../aide-depots';

test('Copier : presse-papiers, ou fenêtre de copie quand il est refusé', async ({ page, context, browser }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('copie-maven')));
  try {
    await envoiMaven(ctx, nom, 'com.example.preuve', 'copie', '2.0.0');
    const id = (await (await ctx.get(`/api/v1/components?repository=${nom}`)).json()).items[0].id;
    const adresse = `/components/${nom}/${encodeURIComponent(id)}`;

    await context.grantPermissions(['clipboard-read', 'clipboard-write']);
    await connecter(page);
    await page.goto(adresse);
    const panneau = page.getByRole('region', { name: 'How to use' });
    await panneau.getByRole('button', { name: 'Copy this snippet' }).click();
    await expect(page.locator('hds-alert').filter({ hasText: 'Snippet copied' }).first()).toBeVisible();
    expect(await page.evaluate(() => navigator.clipboard.readText())).toContain('<artifactId>copie</artifactId>');

    const refuse = await browser.newContext({ baseURL: process.env['BASE_URL'] });
    const p2 = await refuse.newPage();
    await p2.addInitScript(() => {
      Object.defineProperty(navigator, 'clipboard', { value: { writeText: () => Promise.reject(new Error('refusé')) } });
    });
    await connecter(p2);
    await p2.goto(adresse);
    await p2.getByRole('region', { name: 'How to use' }).getByRole('button', { name: 'Copy this snippet' }).click();
    const fenetre = p2.getByRole('dialog', { name: 'Press Ctrl+C to copy, then Enter' });
    await expect(fenetre).toBeVisible();
    await expect(fenetre.getByText('Paste this snippet into the settings of your tool.')).toBeVisible();
    const texte = fenetre.getByRole('textbox', { name: 'Text to copy' });
    await expect(texte).toHaveValue(/<artifactId>copie<\/artifactId>/);
    expect(await texte.evaluate((t: HTMLTextAreaElement) => t.selectionEnd - t.selectionStart)).toBeGreaterThan(20);
    await texte.press('Enter');
    await expect(fenetre).toHaveCount(0);
    await refuse.close();
  } finally {
    await supprimer(ctx, `/api/v1/repositories/${nom}`);
    await ctx.dispose();
  }
});
