import { Page, expect, test } from '@playwright/test';

// X-014, D-032 : l'étape « Storage » de l'assistant de setup d'une installation neuve, à l'écran (F-STOCKAGE-073 ;
// RG-STOCKAGE-123, RG-STOCKAGE-124 ; cas S61 à S63). Joué par exigences/X-014/setup-stockage.py (passe « ecran ») contre
// l'installation d'essai qu'il monte, mode compose, réglages S3 du déploiement = MinIO de la pile : BASE_URL, jeton
// HANGAR_X014_JETON, mot de passe de l'administrateur à créer HANGAR_X014_MDP, préfixe S3 HANGAR_X014_PREFIXE (jamais
// affichés). Les étapes des autres modules gardent leurs valeurs proposées, sauf la clé (case à cocher) et le compte.
const jeton = process.env['HANGAR_X014_JETON'] ?? '';
const mdp = process.env['HANGAR_X014_MDP'] ?? '';
const prefixe = process.env['HANGAR_X014_PREFIXE'] ?? '';

const titre = (page: Page) => page.getByRole('heading', { level: 1 });
const suivant = (page: Page) => page.getByRole('button', { name: 'Next' });

async function jusqua(page: Page, etape: string) {
  for (let i = 0; i < 8; i++) {
    if ((await titre(page).textContent())?.trim() === etape) return;
    await suivant(page).click();
    await page.waitForTimeout(300);
    await expect(titre(page)).not.toHaveText('', { timeout: 20_000 });
  }
  await expect(titre(page)).toHaveText(etape);
}

test('installation neuve : étape « Storage » (préchoix, test, S3 injoignable, S3), récapitulatif, fin', async ({ page }) => {
  expect(jeton.length).toBeGreaterThanOrEqual(32);
  await page.goto('/');
  await expect(titre(page)).toHaveText('Set up Hangar');
  await page.getByLabel('Setup token').fill(jeton);
  await page.getByRole('button', { name: 'Start' }).click();
  await expect(titre(page)).not.toHaveText('Set up Hangar', { timeout: 20_000 });

  await jusqua(page, 'Encryption key');
  await page.getByLabel('I have stored this key in a safe place').check();
  await suivant(page).click();

  // RG-STOCKAGE-123 : préchoix « Shared folder » hors kubernetes, pas d'avertissement de volume partagé.
  await jusqua(page, 'Storage');
  await expect(page.getByText('Where Hangar keeps the files of your repositories. This becomes the storage named default.')).toBeVisible();
  await expect(page.getByRole('radio', { name: /^Shared folder/ })).toBeChecked();
  await expect(page.getByText('<data>/blobs/default')).toBeVisible();
  await expect(page.getByText('All Hangar replicas must share this folder (ReadWriteMany volume).')).toHaveCount(0);
  await page.getByRole('button', { name: 'Test connection' }).click();
  await expect(page.getByText('Connection succeeded.')).toBeVisible({ timeout: 30_000 });

  // S3 : champs pré-remplis par le déploiement (MinIO de la pile), clé secrète gardée, jamais montrée.
  await page.getByRole('radio', { name: /^S3/ }).check();
  await expect(page.getByRole('textbox', { name: 'S3 address', exact: true })).toHaveValue('http://minio:9000');
  await expect(page.getByRole('textbox', { name: 'Bucket', exact: true })).toHaveValue('hangar');
  await expect(page.getByRole('textbox', { name: 'Secret key', exact: true })).not.toHaveValue(/[^*]/);

  // S63 : service injoignable : « Next » refusé avec le message du test, on reste sur l'étape.
  await page.getByRole('textbox', { name: 'S3 address', exact: true }).fill('http://minio:9999');
  await page.getByRole('textbox', { name: 'Bucket', exact: true }).fill('hangar-essai');
  await page.getByRole('textbox', { name: 'Prefix', exact: true }).fill(prefixe);
  await suivant(page).click();
  await expect(page.getByText(/^Connection failed: /).first()).toBeVisible({ timeout: 60_000 });
  await expect(titre(page)).toHaveText('Storage');

  // S62 : MinIO de la pile, compartiment hangar-essai : test réussi, « Next » accepté.
  await page.getByRole('textbox', { name: 'S3 address', exact: true }).fill('http://minio:9000');
  await page.getByRole('button', { name: 'Test connection' }).click();
  await expect(page.getByText('Connection succeeded.')).toBeVisible({ timeout: 30_000 });
  await suivant(page).click();
  await expect(titre(page)).not.toHaveText('Storage', { timeout: 30_000 });

  // Compte administrateur nominatif (autres étapes : valeurs proposées).
  await jusqua(page, 'Administrator account');
  await page.getByLabel('Username').fill('x014s.ecran');
  await page.getByLabel('First name').fill('Essai');
  await page.getByLabel('Last name').fill('Stockage');
  await page.getByLabel('Email').fill('x014s.ecran@example.org');
  await page.getByRole('textbox', { name: 'Password', exact: true }).fill(mdp);
  await page.getByLabel('Confirm password').fill(mdp);
  await suivant(page).click();
  await expect(titre(page)).not.toHaveText('Administrator account', { timeout: 20_000 });

  // Récapitulatif : le choix de l'étape « Storage », puis fin.
  await jusqua(page, 'Review');
  await expect(page.getByText('S3 bucket hangar-essai at http://minio:9000')).toBeVisible();
  await page.getByRole('button', { name: 'Finish' }).click();
  await expect(titre(page)).toHaveText('Hangar is ready', { timeout: 120_000 });
});
