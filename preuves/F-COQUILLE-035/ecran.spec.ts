// F-COQUILLE-035 : page de test des champs dynamiques de l'origine (#browse/testform) : non reprise dans Hangar (RG-COQUILLE-089,
// Q-TRV-002, C54). Aucune page « Dynamic Form Field Test » : /testform mène à « Page not found » ; /browse/testform est,
// dans Hangar, l'adresse du parcours d'un dépôt nommé « testform » (CONTENU) : aucun formulaire de test, le dépôt inconnu est
// dit (choix de l'équipe, ecarts.md). Les champs décrits par le serveur se prouvent sur les vrais écrans (F-COQUILLE-031).
import { connecter, expect, test } from '../aide-ecrans';

test('Page de test : absente', async ({ page }) => {
  await connecter(page);
  await page.goto('/testform');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Page not found');
  await page.goto('/browse/testform');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('testform');
  await expect(page.locator('hds-alert').filter({ hasText: /testform|not found|does not exist|No repository/i }).first()).toBeVisible();
  await expect(page.getByRole('heading', { name: /Dynamic Form Field Test|Test form/i })).toHaveCount(0);
  await expect(page.locator('main').getByRole('textbox')).toHaveCount(0);
});
