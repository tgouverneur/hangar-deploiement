// F-COQUILLE-032 : formulaire de réglages commun (RG-COQUILLE-084, C43) sur Email server : non modifié, « Save » et
// « Cancel » inactifs ; après une saisie, actifs ; « Cancel » rend la valeur enregistrée et les rend inactifs. Rien n'est
// enregistré.
import { connecter, expect, test } from '../aide-ecrans';

test('Réglages : Save et Cancel actifs seulement après une modification', async ({ page }) => {
  await connecter(page);
  await page.goto('/settings/email');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Email server');
  const save = page.getByRole('button', { name: 'Save', exact: true });
  const cancel = page.getByRole('button', { name: 'Cancel', exact: true });
  await expect(save).toBeDisabled();
  await expect(cancel).toBeDisabled();
  const hote = page.getByRole('textbox', { name: 'Host', exact: true });
  const avant = await hote.inputValue();
  await hote.fill('mail.example.org');
  await expect(save).toBeEnabled();
  await expect(cancel).toBeEnabled();
  await cancel.click();
  await expect(hote).toHaveValue(avant);
  await expect(save).toBeDisabled();
  await expect(cancel).toBeDisabled();
});
