// F-FORMATS-088 : écran Administration > Repository > Formats contre la pile de démonstration (RG-FORMATS-148, 149 ;
// hypothèse de Q-FORMATS-010) : rien n'est changé. Les sept cases, cochées ; maven2 décoché puis « Save » : le serveur
// refuse (409 format.in-use) et l'écran le dit ; « Cancel » remet l'état enregistré. La bascule réelle : scénarios de
// F-FORMATS-089 et -090 (installation neuve, écran compris).
import { connecter, expect, test } from '../aide-ecrans';

const LIBELLES = [
  'Maven 2 (mvn, Gradle)',
  'APT (Debian, Ubuntu)',
  'Raw (any file, curl)',
  'Docker (docker, OCI images, Helm OCI charts)',
  'npm',
  'PyPI (pip, twine)',
  'Helm (chart repositories)',
];

test('Formats : sept cases cochées ; couper maven2 et ses dépôts est refusé, Cancel remet l\'état', async ({ page }) => {
  await connecter(page);
  await page.getByRole('navigation', { name: 'Main' }).getByRole('link', { name: 'Formats', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/formats$/);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Formats');
  await expect(page.getByText('Choose which formats this Hangar serves.', { exact: false })).toBeVisible();
  for (const l of LIBELLES) await expect(page.getByLabel(l, { exact: true })).toBeChecked();
  await expect(page.getByRole('button', { name: 'Save' })).toBeDisabled();

  const maven = page.getByLabel('Maven 2 (mvn, Gradle)', { exact: true });
  await maven.uncheck();
  const reponse = page.waitForResponse((r) => r.url().endsWith('/api/v1/formats/maven2') && r.request().method() === 'PUT');
  await page.getByRole('button', { name: 'Save' }).click();
  expect((await reponse).status()).toBe(409);
  await expect(page.locator('hds-alert.hds-alert--danger')).toContainText('The maven2 format still has repositories: ');
  await expect(page.locator('hds-alert.hds-alert--danger')).toContainText('Delete them first.');
  await expect(maven).not.toBeChecked();
  await page.getByRole('button', { name: 'Cancel' }).click();
  await expect(maven).toBeChecked();
  await page.reload();
  await expect(page.getByLabel('Maven 2 (mvn, Gradle)', { exact: true })).toBeChecked();
});
