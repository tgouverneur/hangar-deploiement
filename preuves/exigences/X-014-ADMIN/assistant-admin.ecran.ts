import { Page, expect, test } from '@playwright/test';

// X-014, X-017, D-032, D-035 : l'assistant de setup d'une installation neuve, à l'écran, de bout en bout, parties ADMIN
// (F-ADMIN-154 à 160, 162, 163 ; RG-ADMIN-101 à 112, 120 à 123). Joué par exigences/X-014-ADMIN/setup-admin.py (passe
// « ecran ») contre l'installation d'essai qu'il monte : BASE_URL, jeton HANGAR_X014A_JETON, mot de passe de
// l'administrateur à créer HANGAR_X014A_MDP (jamais affichés), adresse du fichier des versions d'essai
// HANGAR_X014A_VERSIONS. Les étapes des autres modules gardent leurs valeurs proposées (sauf ce qu'elles exigent).
const jeton = process.env['HANGAR_X014A_JETON'] ?? '';
const mdp = process.env['HANGAR_X014A_MDP'] ?? '';
const versions = process.env['HANGAR_X014A_VERSIONS'] ?? '';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const suivant = (page: Page) => page.getByRole('button', { name: 'Next', exact: true });
const progression = (page: Page) => page.getByText(/^Step \d+ of \d+$/);

async function etape(page: Page, nom: string, n: number, total: number) {
  await expect(titre(page)).toHaveText(nom, { timeout: 20_000 });
  await expect(progression(page)).toHaveText(`Step ${n} of ${total}`);
}

test('installation neuve : jeton, chaque étape, récapitulatif, fin, connexion, écran Updates et bandeau', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  await page.goto('/');

  // F-ADMIN-155, RG-ADMIN-104 : écran du jeton, champ obligatoire, jeton faux refusé (champ vidé), jeton juste.
  await expect(titre(page)).toHaveText('Set up Hangar');
  await expect(page.getByText('Enter the setup token shown by the installer or in the server logs.')).toBeVisible();
  await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(page.getByText('Enter the setup token.')).toBeVisible();
  await page.getByLabel('Setup token').fill('x014a-jeton-faux-de-plus-de-trente-deux-caracteres');
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(page.getByText('This setup token is not valid.')).toBeVisible();
  await expect(page.getByLabel('Setup token')).toHaveValue('');
  await page.getByLabel('Setup token').fill(jeton);
  await page.getByRole('button', { name: 'Start' }).click();

  // RG-ADMIN-101 : mode compose, 12 étapes (pas de certificat) ; liste des étapes ; « Back » absent à la première.
  await etape(page, 'Public address', 1, 12);
  const liste = page.getByRole('navigation', { name: 'Setup steps' });
  await expect(liste.getByRole('listitem')).toHaveText([
    /Public address/, /Encryption key/, /Formats/, /Storage/, /Default repositories/, /Sign-in sources/,
    /Passwords and sessions/, /Administrator account/, /Guest access/, /Email/, /Updates/, /Review/]);
  await expect(page.getByRole('button', { name: 'Back' })).toHaveCount(0);
  await suivant(page).click();

  // RG-ADMIN-102 : étape validée cochée ; « Back » revient avec les valeurs.
  await etape(page, 'Encryption key', 2, 12);
  await expect(liste.getByRole('listitem').first()).toContainText('(done)');
  await page.getByRole('button', { name: 'Back' }).click();
  await etape(page, 'Public address', 1, 12);
  await suivant(page).click();
  await etape(page, 'Encryption key', 2, 12);
  await page.getByLabel('I have stored this key in a safe place').check();
  await suivant(page).click();
  await etape(page, 'Formats', 3, 12);
  await suivant(page).click();
  await etape(page, 'Storage', 4, 12);
  await suivant(page).click();
  await etape(page, 'Default repositories', 5, 12);
  await expect(page.getByRole('checkbox', { name: /Create the default Maven repositories/ })).toBeChecked();
  await suivant(page).click();
  await etape(page, 'Sign-in sources', 6, 12);
  await suivant(page).click();
  await etape(page, 'Passwords and sessions', 7, 12);
  await suivant(page).click();
  await etape(page, 'Administrator account', 8, 12);
  await page.getByLabel('Username').fill('x014a.ecran');
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Ecran');
  await page.getByLabel('Email').fill('x014a.ecran@example.org');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();
  await etape(page, 'Guest access', 9, 12);
  await suivant(page).click();

  // RG-ADMIN-102 : page rechargée → reprise à la première étape non validée.
  await etape(page, 'Email', 10, 12);
  await page.reload();
  await etape(page, 'Email', 10, 12);

  // F-ADMIN-159, RG-ADMIN-109 : « plus tard » par défaut ; SMTP ouvre les champs ; « Send test email » sans rien enregistrer.
  await expect(page.getByRole('radio', { name: /Set up email later/ })).toBeChecked();
  await expect(page.getByRole('textbox', { name: 'Host' })).toHaveCount(0);
  await page.getByRole('radio', { name: /Send email through an SMTP server/ }).check();
  await page.getByRole('textbox', { name: 'Host' }).fill('mailpit');
  await page.getByRole('spinbutton', { name: 'Port' }).fill('1025');
  await page.getByRole('textbox', { name: 'Sender address' }).fill('hangar-x014a@example.org');
  await page.getByLabel('Send a test email to').fill('x014a.ecran.test@example.org');
  await page.getByRole('button', { name: 'Send test email' }).click();
  await expect(page.getByText('Test email sent.')).toBeVisible({ timeout: 30_000 });
  await page.getByRole('radio', { name: /Set up email later/ }).check();
  await suivant(page).click();

  // F-ADMIN-160, RG-ADMIN-110 : contrôle actif par défaut ; « Test » lit le fichier des versions.
  await etape(page, 'Updates', 11, 12);
  await expect(page.getByText('Hangar reads a public file that lists its versions. Nothing about your installation is sent.')).toBeVisible();
  await expect(page.getByRole('checkbox', { name: /Check for new Hangar versions/ })).toBeChecked();
  await page.getByLabel('Version file address').fill(versions);
  await page.getByRole('button', { name: 'Test', exact: true }).click();
  await expect(page.getByText('Latest version: 1.4.0.')).toBeVisible({ timeout: 30_000 });
  await suivant(page).click();

  // F-ADMIN-158, RG-ADMIN-111 : récapitulatif, « Not set up » pour le courriel, « Edit » ramène à l'étape.
  await etape(page, 'Review', 12, 12);
  await expect(page.getByText('Not set up')).toBeVisible();
  await expect(page.getByText(`On, from ${versions}`)).toBeVisible();
  await expect(page.getByText('x014a.ecran').first()).toBeVisible();
  await page.getByRole('button', { name: 'Edit Email' }).click();
  await etape(page, 'Email', 10, 12);
  await suivant(page).click();
  await etape(page, 'Updates', 11, 12);
  await suivant(page).click();
  await etape(page, 'Review', 12, 12);
  await page.getByRole('button', { name: 'Finish' }).click();

  // RG-ADMIN-112 : « Hangar is ready », un seul bouton « Sign in », l'administrateur n'est pas connecté d'office.
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 60_000 });
  await expect(page.getByText('Your installation is set up and secured. Sign in with the administrator account you created.')).toBeVisible();
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin$/);
  await page.getByLabel('Username').fill('x014a.ecran');
  await page.getByLabel('Password').fill(mdp);
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).not.toHaveURL(/\/signin$/, { timeout: 20_000 });
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();

  // RG-ADMIN-100 : l'assistant ne revient plus, à aucune adresse.
  await page.goto('/setup');
  await expect(page.getByText('Set up Hangar')).toHaveCount(0);
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();

  // Q-SECURITE-013, RG-SECURITE-153, F-ADMIN-158 (cas C115) : la ligne d'audit « installation terminée », lue à l'écran
  // (Operations > Logs, fichier audit/audit.log de l'instance) : au nom de l'assistant, avec le compte créé, sans secret.
  const instances = (await (await page.request.get('/api/v1/logs/instances')).json()).items as { id: string }[];
  expect(instances).toHaveLength(1);
  await page.goto(`/operations/logs/${encodeURIComponent(instances[0].id)}?file=audit/audit.log`);
  const contenu = page.locator('pre.adm-pre');
  await expect(contenu).toContainText('"domain":"setup"', { timeout: 30_000 });
  const lignes = ((await contenu.textContent()) ?? '').split('\n').filter((l) => l.includes('"domain":"setup"'));
  expect(lignes).toHaveLength(1);
  const ligne = JSON.parse(lignes[0]) as { type: string; context: string; initiator: string; attributes: Record<string, string> };
  expect(ligne.type).toBe('finished');
  expect(ligne.context).toBe('system');
  expect(ligne.initiator).toMatch(/^setup-wizard\/[0-9a-fA-F.:]+$/);
  expect(ligne.attributes.administrator).toBe('x014a.ecran');
  expect(ligne.attributes.administratorName).toBe('Essai Ecran');
  expect(ligne.attributes.administratorRoles).toBe('hangar-admin');
  expect(ligne.attributes.anonymousAccess).toBe('false');
  const tout = (await contenu.textContent()) ?? '';
  expect(tout.includes(mdp)).toBe(false);
  expect(tout.includes(jeton)).toBe(false);

  // F-ADMIN-163, RG-ADMIN-123 : écran Updates ; « Check now » ; F-ADMIN-162, RG-ADMIN-122 : bandeau, « Dismiss ».
  await page.goto('/operations/updates');
  await expect(titre(page)).toHaveText('Updates');
  await expect(page.getByText('1.3.2').first()).toBeVisible();
  await expect(page.getByText('Update this installation with the tools that deployed it.')).toBeVisible();
  await page.getByRole('button', { name: 'Check now' }).click();
  await expect(page.getByText(/New version available/).first()).toBeVisible({ timeout: 30_000 });
  await page.reload();
  const bandeau = page.getByText('Hangar 1.4.0 is available. You are running 1.3.2.');
  await expect(bandeau).toBeVisible({ timeout: 30_000 });
  await expect(page.getByRole('region', { name: 'New version' }).getByRole('link', { name: "What's new" })).toHaveAttribute('href', 'https://releases.example.org/releases/1.4.0');
  await page.getByRole('region', { name: 'New version' }).getByRole('button', { name: 'Dismiss' }).click();
  await expect(bandeau).toHaveCount(0);
  await page.reload();
  await expect(titre(page)).toHaveText('Updates');
  await expect(bandeau).toHaveCount(0);
});
