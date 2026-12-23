// F-AIDE-009 (RG-AIDE-011 ; R-A-04) : preuve d'écran (Playwright), contre la pile. L'infobulle d'un champ : icône après le
// libellé, phrase lue avec le champ (aria-describedby), « Learn more » et F1 ouvrent l'ancre du champ dans le panneau,
// Échap le ferme, la saisie reste. Écrite à la vérification AIDE X-012 à X-017 (2026-12-23) ; F-AIDE-009 reste en-cours
// (infobulles de l'assistant de setup et de l'écran Formats manquantes) : rejouée seulement quand elle sera livrée.
import { connecter, expect, test } from '../aide-ecrans';
import { horsLigne, panneau } from '../aide-documentation';

test('infobulle du nom d\'un dépôt proxy : description, F1, Learn more, saisie gardée', async ({ page }) => {
  const dehors = await horsLigne(page);
  await connecter(page);
  await page.goto('/admin/repositories/new/maven2/proxy');
  const nom = page.getByRole('textbox', { name: /^Name/ });
  await nom.fill('maven-copie-aide');
  const icone = page.locator('hds-text-field[name="name"] app-field-help button');
  await expect(icone).toBeVisible();
  const bulle = (await icone.getAttribute('aria-describedby'))!;
  expect((await nom.getAttribute('aria-describedby'))?.split(' ')).toContain(bulle);
  await expect(nom).toHaveAccessibleDescription(/cannot be changed later/);
  const tip = page.locator('hds-text-field[name="name"] [role="tooltip"]');
  await icone.hover();
  await expect(tip).toBeVisible();
  await expect(tip.getByRole('link', { name: 'Learn more' })).toHaveAttribute('href', '/help/repositories/repositories#admin-repository-name');
  await page.mouse.move(0, 0);
  await nom.focus();
  await page.keyboard.press('F1');
  const cote = panneau(page);
  await expect(cote.locator('#admin-repository-name')).toBeInViewport();
  await page.keyboard.press('Escape');
  await expect(cote).toHaveCount(0);
  await expect(nom).toBeFocused();
  await icone.click();
  await tip.getByRole('link', { name: 'Learn more' }).click();
  await expect(cote.locator('#admin-repository-name')).toBeInViewport();
  await cote.getByRole('button', { name: 'Close help' }).click();
  await expect(nom).toHaveValue('maven-copie-aide');
  expect(dehors).toEqual([]);
});
