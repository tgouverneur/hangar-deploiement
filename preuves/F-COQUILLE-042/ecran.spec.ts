// F-COQUILLE-042 : menu de gauche selon les droits (RG-COQUILLE-056, RG-COQUILLE-039 ; C30, C24). Administrateur : sections
// Components, Repositories, Access, Operations, Help ; Search est un groupe (Keyword, Advanced, une entrée par format). alice
// (demo-dev) : Home, Components et Help seulement, aucune entrée grisée ; une page réservée tapée à la main : page de refus
// avec lien vers Home (C24).
import { connecter, expect, test } from '../aide-ecrans';
import { menu, sections } from '../aide-coquille-menu';

test('Menu : toutes les sections pour l’administrateur, les seules permises pour alice', async ({ page }) => {
  await connecter(page);
  await expect(sections(page)).toHaveText(['Components', 'Repositories', 'Access', 'Operations', 'Help']);
  await expect(menu(page).getByRole('link', { name: 'Home', exact: true })).toBeVisible();
  const recherche = menu(page).getByRole('button', { name: 'Search', exact: true });
  await recherche.click();
  await expect(recherche).toHaveAttribute('aria-expanded', 'true');
  await expect(menu(page).getByRole('link', { name: 'Keyword', exact: true })).toBeVisible();
  await expect(menu(page).getByRole('link', { name: 'Advanced', exact: true })).toBeVisible();
  await menu(page).getByRole('link', { name: 'Repositories', exact: true }).click();
  await expect(page).toHaveURL(/\/admin\/repositories$/);
  await expect(menu(page).locator('[aria-current="page"]')).toHaveText(/Repositories/);

  await page.getByRole('banner').getByRole('link', { name: /^My account/ }).click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await connecter(page, 'alice', 'demo-alice-2026');
  await expect(sections(page)).toHaveText(['Components', 'Help']);
  for (const absent of ['Repositories', 'Users', 'Tasks', 'Capabilities'])
    await expect(menu(page).getByRole('link', { name: absent, exact: true })).toHaveCount(0);
  await expect(menu(page).locator('[aria-disabled="true"], [disabled]')).toHaveCount(0);
  await page.goto('/admin/repositories');
  await expect(page).toHaveURL(/\/admin\/repositories$/);
  await expect(page.getByRole('link', { name: 'Back to Home' })).toBeVisible();
  await expect(page.getByRole('heading', { level: 1 })).not.toHaveText('Repositories');
});
