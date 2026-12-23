import { Page, expect, test } from '@playwright/test';

// X-014, X-015 : l'aide de l'assistant de setup d'une installation neuve (F-AIDE-007, RG-AIDE-015 ; R-A-16). Joué par
// exigences/X-014/setup-aide.py contre l'installation d'essai qu'il monte : BASE_URL, jeton HANGAR_X014_JETON, mot de passe
// de l'administrateur à créer HANGAR_X014_MDP (jamais affichés). Avant le setup, /help ne sert que l'assistant ; le jeton
// et chaque étape ont leur aide, ouverte dans le panneau sur la section de install/setup-wizard qui porte l'identifiant de
// l'étape, sans « Open full page » ; le setup va jusqu'au bout (valeurs proposées) ; ensuite la documentation s'ouvre.
const jeton = process.env['HANGAR_X014_JETON'] ?? '';
const mdp = process.env['HANGAR_X014_MDP'] ?? '';
export const ADMIN_AIDE = 'x015.aide';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const panneau = (page: Page) => page.locator('aside.hds-drawer');

/** « Help for this step » : le panneau s'ouvre sur l'ancre, sans « Open full page » ; puis on le ferme. */
async function aideEtape(page: Page, ancre: string) {
  await page.getByRole('button', { name: 'Help for this step' }).click();
  const cote = panneau(page);
  await expect(cote.locator(`[id="${ancre}"]`)).toBeInViewport({ timeout: 15_000 });
  await expect(cote.getByRole('link', { name: 'Open full page' })).toHaveCount(0);
  await cote.getByRole('button', { name: 'Close help' }).click();
  await expect(cote).toHaveCount(0);
}

test('assistant de setup : aide du jeton et de chaque étape, puis documentation après la fin', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  const dehors: string[] = [];
  const pile = new URL(process.env['BASE_URL']!).origin;
  await page.route((u) => u.origin !== pile && !u.protocol.startsWith('data'), (r) => (dehors.push(r.request().url()), r.abort()));
  const doc = await (await page.request.get('/help-content/pages/install/setup-wizard.json')).json();
  const ancres = new Set<string>(doc.toc.map((t: { id: string }) => t.id));

  // R-A-16 : avant le setup, /help ne sert que l'assistant.
  await page.goto('/help');
  await expect(titre(page)).toHaveText('Set up Hangar');
  await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
  await expect(page.getByRole('searchbox', { name: 'Search the docs' })).toHaveCount(0);
  await page.goto('/help/clients/maven');
  await expect(titre(page)).toHaveText('Set up Hangar');

  // L'aide du jeton.
  await aideEtape(page, 'token');
  await page.getByLabel('Setup token').fill(jeton);
  const ouverture = page.waitForResponse((r) => r.url().endsWith('/api/v1/setup/session') && r.request().method() === 'POST');
  await page.getByRole('button', { name: 'Start' }).click();
  const etat = await (await ouverture).json();
  const etapes: { id: string; title: string }[] = etat.steps;
  expect(etapes.length).toBeGreaterThan(8);
  // Chaque étape offerte a sa section dans la documentation embarquée.
  expect(etapes.map((e) => e.id).filter((id) => !ancres.has(id))).toEqual([]);

  for (const e of etapes) {
    await expect(titre(page)).toHaveText(e.title, { timeout: 20_000 });
    await aideEtape(page, e.id);
    if (e.id === 'encryption-key') {
      await page.getByLabel('I have stored this key in a safe place').check();
    } else if (e.id === 'administrator-account') {
      await page.getByLabel('Username').fill(ADMIN_AIDE);
      await page.getByLabel('First name').fill('Essai');
      await page.getByLabel('Last name').fill('Aide');
      await page.getByLabel('Email').fill('x015.aide@example.org');
      await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
      await page.getByLabel('Confirm password').fill(mdp);
    }
    if (e.id === 'review') {
      await page.getByRole('button', { name: 'Finish' }).click();
    } else {
      await page.getByRole('button', { name: 'Next' }).click();
    }
  }
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 60_000 });
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin/);
  await page.getByLabel('Username').fill(ADMIN_AIDE);
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible({ timeout: 20_000 });

  // Après la fin : la documentation est servie, avec l'aide de l'assistant comme les autres pages.
  await page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Documentation' }).click();
  await expect(titre(page)).toHaveText('Documentation');
  await page.goto('/help/install/setup-wizard#administrator-account');
  await expect(titre(page)).toHaveText('Setup wizard');
  await expect(page.locator('.help-article [id="administrator-account"]')).toBeInViewport();
  expect(dehors).toEqual([]);
});
