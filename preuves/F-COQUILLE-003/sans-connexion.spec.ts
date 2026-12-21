// preuve: seule (état commun de la pile : accès invité coupé puis rétabli)
// F-COQUILLE-003 : About sans connexion (Q-COQUILLE-007, Q-COQUILLE-008 ; C62, C63 ; RG-COQUILLE-007, RG-COQUILLE-043,
// RG-SOCLE-081). Accès invité coupé : /about mène à « Sign in », puis revient à About ; GET /ui/about sans identifiants
// → 401 auth.required, sans « Hangar/<version> » dans Server ; connecté : Server: Hangar/<version>. Accès invité actif :
// About visible sans connexion, l'appel répond 200 avec Server. Le cas par instance (sans aucun en-tête Server, vu par
// l'autre en 5 s) est dans exigences/X-002/coquille-re.py.
import { request } from '@playwright/test';
import { MOT_DE_PASSE, UTILISATEUR, api, expect, invite, test } from '../aide-ecrans';

test('About : connexion demandée quand l’invité est coupé ; version cachée au visiteur', async ({ page }) => {
  test.setTimeout(90_000);
  await invite(false);
  try {
    const visiteur = await request.newContext({ baseURL: process.env['BASE_URL'] });
    const refus = await visiteur.get('/api/v1/ui/about');
    expect(refus.status()).toBe(401);
    expect((await refus.json()).code).toBe('auth.required');
    expect(refus.headers()['server'] ?? '').not.toContain('Hangar');
    await visiteur.dispose();

    const ctx = await api();
    const vu = await ctx.get('/api/v1/ui/about');
    expect(vu.status()).toBe(200);
    expect(vu.headers()['server']).toBe(`Hangar/${(await vu.json()).version}`);
    await ctx.dispose();

    await page.goto('/about');
    await expect(page).toHaveURL(/\/signin/);
    await page.getByLabel('Username').fill(UTILISATEUR);
    await page.getByLabel('Password').fill(MOT_DE_PASSE);
    await page.getByRole('button', { name: 'Sign in', exact: true }).click();
    await expect(page).toHaveURL(/\/about$/);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('About Hangar');
  } finally {
    await invite(true);
  }
  const visiteur = await request.newContext({ baseURL: process.env['BASE_URL'] });
  const permis = await visiteur.get('/api/v1/ui/about');
  expect(permis.status()).toBe(200);
  expect(permis.headers()['server']).toMatch(/^Hangar\//);
  await visiteur.dispose();
  const anonyme = await page.context().browser()!.newPage({ baseURL: process.env['BASE_URL'] });
  await anonyme.goto('/about');
  await expect(anonyme.getByRole('heading', { level: 1 })).toHaveText('About Hangar');
  await expect(anonyme.getByText('Revision')).toBeVisible();
  await anonyme.close();
});
