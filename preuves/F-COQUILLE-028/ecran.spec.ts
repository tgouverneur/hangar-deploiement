// F-COQUILLE-028 : panneau « How to use » (RG-COQUILLE-080) sur la fiche d'un composant maven (CONTENU) : liste « Tool »
// des outils du format, texte de l'extrait choisi (texte brut, jamais du HTML : le <dependency> se lit tel quel) ; l'outil
// choisi est gardé par format dans ce navigateur (rechargement : toujours « Gradle Groovy DSL »).
import { api, connecter, expect, test, unique } from '../aide-ecrans';
import { depot, envoiMaven, mavenHosted, supprimer } from '../aide-depots';

test('How to use : outils du format, extrait en texte, choix gardé', async ({ page }) => {
  test.setTimeout(60_000);
  const ctx = await api();
  const nom = await depot(ctx, mavenHosted(unique('usage-maven')));
  try {
    await envoiMaven(ctx, nom, 'com.example.preuve', 'coquille', '1.0.0');
    const id = (await (await ctx.get(`/api/v1/components?repository=${nom}`)).json()).items[0].id;
    await connecter(page);
    await page.goto(`/components/${nom}/${encodeURIComponent(id)}`);
    const panneau = page.getByRole('region', { name: 'How to use' });
    await expect(panneau).toBeVisible();
    const outil = panneau.locator('hds-select[name="tool"] select');
    await expect(outil.locator('option')).toContainText(['Apache Maven', 'Gradle Groovy DSL', 'Gradle Kotlin DSL']);
    await expect(panneau.locator('pre')).toContainText('<dependency>');
    await expect(panneau.locator('pre')).toContainText('<groupId>com.example.preuve</groupId>');
    await outil.selectOption({ label: 'Gradle Groovy DSL' });
    await expect(panneau.locator('pre')).toHaveText("implementation 'com.example.preuve:coquille:1.0.0'");
    await page.reload();
    await expect(page.getByRole('region', { name: 'How to use' }).locator('pre'))
      .toHaveText("implementation 'com.example.preuve:coquille:1.0.0'");
  } finally {
    await supprimer(ctx, `/api/v1/repositories/${nom}`);
    await ctx.dispose();
  }
});
