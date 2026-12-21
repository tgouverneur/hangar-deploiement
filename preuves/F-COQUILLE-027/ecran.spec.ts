// F-COQUILLE-027 : mode débogage de l'écran (RG-COQUILLE-079, C40 ; E-COQUILLE-010). « Allow debug mode » vrai (défaut de la
// capacité, F-COQUILLE-012) et ?debug dans l'adresse : messages détaillés « [hangar] … » dans la console du navigateur
// (ici, la déconnexion pour inactivité, délai d'une minute pour ce navigateur). Sans ?debug, ou débogage interdit : aucun.
import { Page } from '@playwright/test';
import { connecter, expect, test } from '../aide-ecrans';
import { reglagesEcran } from '../aide-coquille';

async function messages(page: Page, debogage: boolean, adresse: string) {
  const vus: string[] = [];
  page.on('console', (m) => m.type() === 'debug' && m.text().startsWith('[hangar]') && vus.push(m.text()));
  await reglagesEcran(page, { inactivityTimeout: 1, debugAllowed: debogage });
  await connecter(page);
  await page.goto(adresse);
  const fenetre = page.getByRole('dialog', { name: 'Still there?' });
  await expect(fenetre.getByText('You were signed out after a period of inactivity.')).toBeVisible({ timeout: 80_000 });
  return vus;
}

test('?debug permis : messages détaillés dans la console', async ({ page }) => {
  test.setTimeout(120_000);
  expect(await messages(page, true, '/?debug')).toContain('[hangar] no activity for 1 min: signing out');
});

test('?debug interdit par les réglages : aucun message', async ({ page }) => {
  test.setTimeout(120_000);
  expect(await messages(page, false, '/?debug')).toEqual([]);
});
