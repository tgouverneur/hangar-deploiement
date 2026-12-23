import { Page, expect, test } from '@playwright/test';

// X-014, D-032 : l'assistant de setup d'une installation neuve, à l'écran, étapes de SECURITE (F-SECURITE-112 à 116 ;
// RG-SECURITE-145 à 150). Joué par exigences/X-014/setup-securite.py (passe « ecran ») contre l'installation d'essai
// qu'il monte : BASE_URL, jeton HANGAR_X014_JETON, mot de passe de l'administrateur à créer HANGAR_X014_MDP, ancien mot de
// passe « admin » HANGAR_X014_ANCIEN (jamais affichés). Les autres étapes gardent leurs valeurs proposées.
// HANGAR_X014_CLE : « hangar » (pas de fichier de clés : clé créée par Hangar) ou « installation » (fichier de clés marqué
// "createdBy": "installation", Q-INSTALLATION-002, cas C114 ; HANGAR_X014_VALEUR_CLE est alors sa valeur, jamais affichée).
const jeton = process.env['HANGAR_X014_JETON'] ?? '';
const mdp = process.env['HANGAR_X014_MDP'] ?? '';
const ancien = process.env['HANGAR_X014_ANCIEN'] ?? '';
const source = process.env['HANGAR_X014_CLE'] ?? 'hangar';
const valeurCle = process.env['HANGAR_X014_VALEUR_CLE'] ?? '';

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

  // F-SECURITE-112, RG-SECURITE-145 : clé créée par Hangar ou par l'installation (C114), montrée une fois, case obligatoire.
  await jusqua(page, 'Encryption key');
  await expect(page.getByText('Hangar encrypts stored passwords and secrets with this key.')).toBeVisible();
  await expect(page.getByText('Shown once')).toBeVisible();
  if (source === 'installation') {
    expect(valeurCle.length).toBeGreaterThan(40);
    await expect(page.getByText('k1', { exact: true }).first()).toBeVisible();
    await expect(page.getByText(valeurCle).first()).toBeVisible();
    await expect(page.getByText(/provided by your deployment/)).toHaveCount(0);
  }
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
  if (source === 'installation') {
    await expect(page.getByText(/\(k1\), stored by you/)).toBeVisible();
  } else {
    await expect(page.getByText(/Created by Hangar \(k-[0-9a-f]{12}\), stored by you/)).toBeVisible();
  }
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

  // Q-SECURITE-013, RG-SECURITE-153, F-SECURITE-117 (C115) : la ligne d'audit « installation terminée », lue à l'écran
  // (Operations > Logs, audit/audit.log de l'instance) : au nom de l'assistant, compte créé, choix de sécurité, sans secret.
  const instances = (await (await page.request.get('/api/v1/logs/instances')).json()).items as { id: string }[];
  expect(instances).toHaveLength(1);
  await page.goto(`/operations/logs/${encodeURIComponent(instances[0].id)}?file=audit/audit.log`);
  const contenu = page.locator('pre.adm-pre');
  await expect(contenu).toContainText('"domain":"setup"', { timeout: 30_000 });
  const tout = (await contenu.textContent()) ?? '';
  const lignes = tout.split('\n').filter((l) => l.includes('"domain":"setup"'));
  expect(lignes).toHaveLength(1);
  const ligne = JSON.parse(lignes[0]) as { type: string; context: string; initiator: string; attributes: Record<string, string> };
  expect(ligne.type).toBe('finished');
  expect(ligne.context).toBe('system');
  expect(ligne.initiator).toMatch(/^setup-wizard\/[0-9a-fA-F.:]+$/);
  expect(ligne.attributes.administrator).toBe('x014.ecran');
  expect(ligne.attributes.administratorName).toBe('Essai Ecran');
  expect(ligne.attributes.administratorRoles).toBe('hangar-admin');
  expect(ligne.attributes.realms).toBe('local');
  expect(ligne.attributes.anonymousAccess).toBe('false');
  expect(ligne.attributes.passwordMinimumLength).toBe('10');
  expect(ligne.attributes.sessionTimeoutMinutes).toBe('20');
  expect(ligne.attributes.encryptionKeySource).toBe(source);
  if (source === 'installation') expect(ligne.attributes.encryptionKeyId).toBe('k1');
  for (const secret of [mdp, jeton, ancien, valeurCle].filter((s) => s.length > 0)) {
    expect(tout.includes(secret)).toBe(false);
  }
});
