import { Page, expect, test } from '@playwright/test';

// X-014, D-032 : l'étape « Formats » de l'assistant de setup d'une installation neuve, à l'écran (F-FORMATS-090,
// RG-FORMATS-153, RG-ADMIN-101), puis l'écran Administration > Repository > Formats (F-FORMATS-088, RG-FORMATS-148).
// Joué par exigences/F-FORMATS-090/setup-formats.py (passe « ecran ») contre l'installation d'essai qu'il monte :
// BASE_URL, jeton HANGAR_X014F_JETON, mot de passe de l'administrateur à créer HANGAR_X014F_MDP (jamais affichés).
// Les étapes des autres modules gardent leurs valeurs proposées.
const jeton = process.env['HANGAR_X014F_JETON'] ?? '';
const mdp = process.env['HANGAR_X014F_MDP'] ?? '';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const suivant = (page: Page) => page.getByRole('button', { name: 'Next' });
const rail = (page: Page) => page.getByRole('navigation', { name: 'Setup steps' });
const CASES: [string, string][] = [
  ['Maven 2', 'mvn, Gradle'],
  ['APT', 'Debian, Ubuntu'],
  ['Raw', 'Any file, curl'],
  ['Docker', 'docker, OCI images, Helm OCI charts'],
  ['npm', ''],
  ['PyPI', 'pip, twine'],
  ['Helm', 'Chart repositories'],
];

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

test('installation neuve : étape Formats (refus, maven2 retire Default repositories), fin, écran Formats', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  await page.goto('/');
  await expect(titre(page)).toHaveText('Set up Hangar');
  await page.getByLabel('Setup token').fill(jeton);
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(titre(page)).not.toHaveText('Set up Hangar', { timeout: 20_000 });

  // RG-FORMATS-153 : texte, une case par format avec sa ligne d'aide, toutes cochées.
  await jusqua(page, 'Formats');
  await expect(page.getByText('A format that is off has no repositories, screens or endpoints. You can change this later.')).toBeVisible();
  for (const [nom, aide] of CASES) {
    await expect(page.getByLabel(nom, { exact: true })).toBeChecked();
    if (aide) await expect(page.getByText(aide, { exact: true })).toBeVisible();
  }
  await expect(rail(page).getByText('Default repositories')).toBeVisible();

  // Aucun format : refusé par le serveur, l'étape reste.
  for (const [nom] of CASES) await page.getByLabel(nom, { exact: true }).uncheck();
  await suivant(page).click();
  await expect(page.getByText('Turn on at least one format.')).toBeVisible();
  await expect(titre(page)).toHaveText('Formats');

  // Raw seul : l'étape « Default repositories » disparaît (RG-ADMIN-101).
  await page.getByLabel('Raw', { exact: true }).check();
  await suivant(page).click();
  await expect(titre(page)).toHaveText('Storage', { timeout: 20_000 });
  await expect(rail(page).getByText('Default repositories')).toHaveCount(0);

  // Retour à Formats : le choix est gardé ; Maven 2 recoché : l'étape revient.
  await page.getByRole('button', { name: 'Back' }).click();
  await expect(titre(page)).toHaveText('Formats');
  await expect(page.getByLabel('Raw', { exact: true })).toBeChecked();
  await expect(page.getByLabel('Maven 2', { exact: true })).not.toBeChecked();
  await page.getByLabel('Maven 2', { exact: true }).check();
  await suivant(page).click();
  await expect(titre(page)).toHaveText('Storage', { timeout: 20_000 });
  await expect(rail(page).getByText('Default repositories')).toBeVisible();
  await suivant(page).click();
  await expect(titre(page)).toHaveText('Default repositories', { timeout: 20_000 });
  await expect(page.getByLabel('Create the default Maven repositories')).toBeChecked();
  await suivant(page).click();

  // Les étapes de SECURITE et d'ADMIN : valeurs proposées, sauf le compte administrateur.
  await jusqua(page, 'Administrator account');
  await page.getByLabel('Username').fill('x014f.ecran');
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Formats');
  await page.getByLabel('Email').fill('x014f.ecran@example.org');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();
  await jusqua(page, 'Review');
  const revue = page.locator('section[aria-labelledby="setup-review-formats"]');
  await expect(revue).toContainText('Maven 2, Raw');
  await expect(page.locator('section[aria-labelledby="setup-review-default-repositories"]')).toContainText('maven-releases');
  await page.getByRole('button', { name: 'Finish' }).click();
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 60_000 });
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin$/);
  await page.getByLabel('Username').fill('x014f.ecran');
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible({ timeout: 20_000 });

  // F-FORMATS-088 : l'état du setup à l'écran Formats ; Helm allumé.
  await page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Formats', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/formats$/);
  await expect(titre(page)).toHaveText('Formats');
  await expect(page.getByLabel('Maven 2 (mvn, Gradle)', { exact: true })).toBeChecked();
  await expect(page.getByLabel('Raw (any file, curl)', { exact: true })).toBeChecked();
  await expect(page.getByLabel('APT (Debian, Ubuntu)', { exact: true })).not.toBeChecked();
  await expect(page.getByLabel('Helm (chart repositories)', { exact: true })).not.toBeChecked();
  await expect(page.getByText('4 repositories')).toBeVisible();
  await page.getByLabel('Helm (chart repositories)', { exact: true }).check();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('Formats saved.')).toBeVisible();
  await page.reload();
  await expect(page.getByLabel('Helm (chart repositories)', { exact: true })).toBeChecked();
});
