// F-DEPOTS-019, F-DEPOTS-100 (Q-DEPOTS-005, E-DEPOTS-012, cas C50 et C51) : preuve d'écran (Playwright), contre la pile. Aucune
// identification Windows (NTLM) n'est offerte : ni pour le distant d'un proxy (« Sign-in to the remote » : None, User name), ni
// pour le mandataire du HTTP sortant. Vérification rattrapage A, DEPOTS (2026-12-20).
import { connecter, expect, test } from '../aide-ecrans';
import { titre } from '../aide-depots';

test('Pas de NTLM : proxy et HTTP sortant', async ({ page }) => {
  test.setTimeout(60_000);
  await connecter(page, undefined, undefined, '/admin/repositories/new');
  await page.getByRole('link', { name: /^maven2 \(proxy\)/ }).click();
  await expect(titre(page)).toHaveText('New maven2 proxy repository');
  const choix = page.getByRole('combobox', { name: 'Sign-in to the remote' });
  await expect(choix.locator('option')).toHaveText(['None', 'User name']);
  await choix.selectOption({ label: 'User name' });
  await expect(page.locator('main')).not.toContainText(/NTLM|Windows/);
  await page.goto('/settings/http');
  await expect(titre(page)).toHaveText('Outbound HTTP');
  await page.getByLabel('Use an HTTP proxy').check();
  await expect(page.locator('main')).not.toContainText(/NTLM|Windows/);
});
