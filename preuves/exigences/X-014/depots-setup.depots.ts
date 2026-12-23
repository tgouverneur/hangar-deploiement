import { Page, expect, test } from '@playwright/test';

// X-014, D-032 : l'assistant de setup d'une installation neuve, à l'écran, étape « Default repositories » (F-DEPOTS-151,
// RG-DEPOTS-131, RG-DEPOTS-132 ; C54). Joué par exigences/X-014/setup-depots.py (passe « ecran ») : BASE_URL, jeton
// HANGAR_X014_JETON, mot de passe de l'administrateur à créer HANGAR_X014_MDP, mot de passe administrateur de la pile
// HANGAR_X014_ANCIEN (jamais affichés). Les étapes des autres modules gardent leurs valeurs proposées, sauf celles qu'il
// faut remplir (clé confirmée, compte administrateur).
const jeton = process.env['HANGAR_X014_JETON'] ?? '';
const mdp = process.env['HANGAR_X014_MDP'] ?? '';
const ancien = process.env['HANGAR_X014_ANCIEN'] ?? '';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const suivant = (page: Page) => page.getByRole('button', { name: 'Next' });

async function jusqua(page: Page, etape: string) {
  for (let i = 0; i < 8; i++) {
    if ((await titre(page).textContent())?.trim() === etape) return;
    if ((await titre(page).textContent())?.trim() === 'Encryption key') {
      await page.getByLabel('I have stored this key in a safe place').check();
    }
    await suivant(page).click();
    await page.waitForTimeout(300);
    await expect(titre(page)).not.toHaveText('', { timeout: 20_000 });
  }
  await expect(titre(page)).toHaveText(etape);
}

test('installation neuve : jeton, chaque étape, « Default repositories » cochée, fin, les quatre dépôts', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  await page.goto('/');
  await expect(titre(page)).toHaveText('Set up Hangar');
  await page.getByLabel('Setup token').fill('x014-depots-jeton-faux-de-plus-de-trente-deux');
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(page.getByText('This setup token is not valid.')).toBeVisible();
  await page.getByLabel('Setup token').fill(jeton);
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(titre(page)).not.toHaveText('Set up Hangar', { timeout: 20_000 });

  // F-DEPOTS-151, RG-DEPOTS-131 : après « Storage », la case cochée, la liste des quatre dépôts, le stockage.
  await jusqua(page, 'Storage');
  await suivant(page).click();
  await expect(titre(page)).toHaveText('Default repositories');
  const caseDepots = page.getByRole('checkbox', { name: 'Create the default Maven repositories' });
  await expect(caseDepots).toBeChecked();
  await expect(page.getByText('They are stored in the default storage.')).toBeVisible();
  await expect(page.locator('ul.setup__list li')).toHaveText(
    ['maven-releases', 'maven-snapshots', 'maven-central (proxy of Maven Central)', 'maven-public (group)']);
  // Décochée puis recochée : « Next » envoie le dernier choix.
  await caseDepots.uncheck();
  await expect(caseDepots).not.toBeChecked();
  await caseDepots.check();
  const envoi = page.waitForRequest((r) => r.method() === 'PUT' && r.url().endsWith('/api/v1/setup/steps/default-repositories'));
  await suivant(page).click();
  expect((await envoi).postDataJSON()).toEqual({ create: true });
  await expect(titre(page)).toHaveText('Sign-in sources');

  await jusqua(page, 'Administrator account');
  await page.getByLabel('Username').fill('x014.ecran');
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Depots');
  await page.getByLabel('Email').fill('x014.ecran@example.org');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();

  // Récapitulatif : les quatre dépôts demandés.
  await jusqua(page, 'Review');
  await expect(page.getByText('maven-releases, maven-snapshots, maven-central, maven-public')).toBeVisible();
  await page.getByRole('button', { name: 'Finish' }).click();
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 60_000 });
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin$/);

  // Plus aucun compte par défaut ; l'administrateur créé entre et voit les quatre dépôts sur default.
  await page.getByLabel('Username').fill('admin');
  await page.getByLabel('Password').fill(ancien);
  const refus = page.waitForResponse((r) => r.url().endsWith('/api/v1/session') && r.request().method() === 'POST');
  await page.getByRole('button', { name: 'Sign in' }).click();
  expect((await refus).status()).toBe(401);
  await page.getByLabel('Username').fill('x014.ecran');
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).not.toHaveURL(/\/signin$/, { timeout: 20_000 });
  await page.goto('/admin/repositories');
  await expect(titre(page)).toHaveText('Repositories');
  for (const [nom, genre] of [['maven-releases', 'Hosted'], ['maven-snapshots', 'Hosted'], ['maven-central', 'Proxy'],
    ['maven-public', 'Group']]) {
    const ligne = page.locator('tbody tr', { has: page.getByText(nom, { exact: true }) });
    await expect(ligne).toHaveCount(1);
    await expect(ligne.locator('td').nth(1)).toHaveText(genre);
    await expect(ligne.locator('td').nth(2)).toHaveText('maven2');
    await expect(ligne.locator('td').nth(3)).toHaveText('default');
  }
  await expect(page.locator('tbody tr')).toHaveCount(4);
});
