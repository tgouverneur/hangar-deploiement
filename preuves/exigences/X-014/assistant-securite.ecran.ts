import { Page, expect, test } from '@playwright/test';

// X-014, D-032 : l'assistant de setup d'une installation neuve, à l'écran, étapes de SECURITE (F-SECURITE-112 à 116 ;
// RG-SECURITE-145 à 150). Joué par exigences/X-014/setup-securite.py (passe « ecran ») contre l'installation d'essai
// qu'il monte : BASE_URL, jeton HANGAR_X014_JETON, mot de passe de l'administrateur à créer HANGAR_X014_MDP, ancien mot de
// passe « admin » HANGAR_X014_ANCIEN (jamais affichés). Les autres étapes gardent leurs valeurs proposées.
const jeton = process.env['HANGAR_X014_JETON'] ?? '';
const mdp = process.env['HANGAR_X014_MDP'] ?? '';
const ancien = process.env['HANGAR_X014_ANCIEN'] ?? '';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const suivant = (page: Page) => page.getByRole('button', { name: 'Next' });

async function jusqua(page: Page, etape: string) {
  // Les étapes d'autres modules gardent leurs valeurs proposées ; au plus 6 « Next ».
  for (let i = 0; i < 6; i++) {
    if ((await titre(page).textContent())?.trim() === etape) return;
    await suivant(page).click();
    await page.waitForTimeout(300);
    await expect(titre(page)).not.toHaveText('', { timeout: 20_000 });
  }
  await expect(titre(page)).toHaveText(etape);
}

test('installation neuve : jeton, étapes de SECURITE avec leurs refus, fin, connexion de l\'administrateur créé', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  await page.goto('/');
  await expect(titre(page)).toHaveText('Set up Hangar');

  // F-ADMIN-155 (vu ici pour entrer) : jeton faux refusé, champ vidé ; jeton juste.
  await page.getByLabel('Setup token').fill('x014-jeton-faux-de-plus-de-trente-deux-caracteres');
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(page.getByText('This setup token is not valid.')).toBeVisible();
  await expect(page.getByLabel('Setup token')).toHaveValue('');
  await page.getByLabel('Setup token').fill(jeton);
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(titre(page)).not.toHaveText('Set up Hangar', { timeout: 20_000 });

  // F-SECURITE-112, RG-SECURITE-145 : clé créée par Hangar, montrée une fois, case obligatoire.
  await jusqua(page, 'Encryption key');
  await expect(page.getByText('Hangar encrypts stored passwords and secrets with this key.')).toBeVisible();
  await expect(page.getByText('Shown once')).toBeVisible();
  await expect(page.getByRole('button', { name: 'Copy' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Download' })).toBeVisible();
  await suivant(page).click();
  await expect(page.getByText('Confirm that you have stored the key.')).toBeVisible();
  await expect(titre(page)).toHaveText('Encryption key');
  await page.getByLabel('I have stored this key in a safe place').check();
  await suivant(page).click();

  // F-SECURITE-115, RG-SECURITE-146 : comptes locaux toujours actifs ; LDAP : « Map directory groups as roles » coché par
  // défaut (RG-SECURITE-110) ; laissé aux comptes locaux seuls.
  await jusqua(page, 'Sign-in sources');
  await expect(page.getByRole('checkbox', { name: /^Local accounts/ })).toBeChecked();
  await expect(page.getByRole('checkbox', { name: /^Local accounts/ })).toBeDisabled();
  await expect(page.getByRole('radio', { name: /^None/ })).toBeChecked();
  await page.getByRole('checkbox', { name: /^LDAP directory/ }).check();
  await expect(page.getByRole('checkbox', { name: 'Map directory groups as roles' })).toBeChecked();
  await page.getByRole('checkbox', { name: /^LDAP directory/ }).uncheck();
  await suivant(page).click();

  // F-SECURITE-116, RG-SECURITE-147, RG-SECURITE-148 : valeurs proposées, puis refus de la longueur, puis 10 et un chiffre.
  await expect(titre(page)).toHaveText('Passwords and sessions');
  await expect(page.getByRole('spinbutton', { name: 'Minimum length' })).toHaveValue('12');
  await expect(page.getByRole('spinbutton', { name: 'Sign out after inactivity (minutes)' })).toHaveValue('30');
  await page.getByRole('spinbutton', { name: 'Minimum length' }).fill('7');
  await suivant(page).click();
  await expect(page.getByText('Enter a length from 8 to 128.')).toBeVisible();
  await page.getByRole('spinbutton', { name: 'Minimum length' }).fill('10');
  await page.getByRole('checkbox', { name: 'A digit' }).check();
  await page.getByRole('spinbutton', { name: 'Sign out after inactivity (minutes)' }).fill('20');
  await suivant(page).click();

  // F-SECURITE-113, RG-SECURITE-149 : nom partagé refusé, politique de l'étape précédente, puis compte nominatif.
  await expect(titre(page)).toHaveText('Administrator account');
  await page.getByLabel('Username').fill('admin');
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Ecran');
  await page.getByLabel('Email').fill('x014.ecran@example.org');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();
  await expect(page.getByText('Choose a personal username, not a shared one such as admin.')).toBeVisible();
  await page.getByLabel('Username').fill('x014.ecran');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill('abcdefghijkl');
  await page.getByLabel('Confirm password').fill('abcdefghijkl');
  await suivant(page).click();
  await expect(page.getByText('Use at least 10 characters, with a digit.')).toBeVisible();
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();

  // F-SECURITE-114, RG-SECURITE-150 : défaut « Require sign-in for everyone ».
  await expect(titre(page)).toHaveText('Guest access');
  await expect(page.getByText('Guests can search, browse and download from the repositories their role allows.')).toBeVisible();
  await expect(page.getByRole('radio', { name: /^Require sign-in for everyone/ })).toBeChecked();
  await suivant(page).click();

  // Récapitulatif : les choix de SECURITE.
  await jusqua(page, 'Review');
  await expect(page.getByText(/Created by Hangar \(k-[0-9a-f]{12}\), stored by you/)).toBeVisible();
  await expect(page.getByText('At least 10 characters.')).toBeVisible();
  await expect(page.getByText('Sign out after 20 minutes without activity.')).toBeVisible();
  await expect(page.getByText('x014.ecran').first()).toBeVisible();
  await page.getByRole('button', { name: 'Finish' }).click();
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 60_000 });
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin$/);

  // Plus aucun compte par défaut : « admin » refusé ; l'administrateur créé entre.
  await page.getByLabel('Username').fill('admin');
  await page.getByLabel('Password').fill(ancien);
  const refus = page.waitForResponse((r) => r.url().endsWith('/api/v1/session') && r.request().method() === 'POST');
  await page.getByRole('button', { name: 'Sign in' }).click();
  expect((await refus).status()).toBe(401);
  await expect(page).toHaveURL(/\/signin$/);
  await expect(page.getByLabel('Password')).toHaveValue('');
  await page.getByLabel('Username').fill('x014.ecran');
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).not.toHaveURL(/\/signin$/, { timeout: 20_000 });
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();
});
