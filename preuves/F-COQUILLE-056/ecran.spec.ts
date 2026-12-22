// F-COQUILLE-056 : preuve d'écran (Playwright), contre la pile, setup fini par [demo] (X-014, RG-COQUILLE-109, RG-COQUILLE-110).
// C72 : setup fini, `/#setup` mène à la page de départ, coquille autour, adresse sans `#setup`.
// C73 : l'assistant ouvert alors que le setup est fini ailleurs : le vrai serveur répond 409 setup.finished au jeton ;
//       l'écran dit « Hangar is already set up. » et « Sign in » mène à la connexion.
// C71 et la bascule sur 503 : la pile a son setup fini ; l'état « à faire » (GET /api/v1/setup, exemple toDoNoSession
//       du contrat admin.yaml) et le 503 setup.required de la garde (commun.yaml, SetupRequired ; coquille.yaml,
//       coquilleGetState) sont rendus au navigateur par page.route : c'est l'image des écrans de la pile qui est éprouvée,
//       la garde du serveur l'est par SetupTest (hangar-backend) et la preuve d'ADMIN.
import { Page, expect, test as base } from '@playwright/test';
import { connecter } from '../aide-ecrans';

// Comme aide-ecrans.ts, mais le 503 rendu exprès par la bascule n'est pas une erreur.
const test = base.extend<{ erreurs: string[] }>({
  erreurs: [
    async ({ page }, use) => {
      const liste: string[] = [];
      page.on('pageerror', (e) => liste.push(e.message));
      page.on('console', (m) => m.type() === 'error' && !/status of (400|401|403|404|409|503)/.test(m.text()) && liste.push(m.text()));
      await use(liste);
      expect(liste).toEqual([]);
    },
    { auto: true },
  ],
});

const A_FAIRE = { required: true, session: false, deploymentMode: null, steps: null, currentStep: null, draft: null };
const SETUP_REQUIS = {
  type: 'urn:hangar:problem:setup.required',
  title: 'Service Unavailable',
  status: 503,
  code: 'setup.required',
  detail: 'Hangar is not set up yet. Complete the setup wizard first.',
  instance: '/api/v1/ui/state',
};

/** Le navigateur lit le setup « à faire » (le reste va à la pile). */
async function setupAFaire(page: Page) {
  await page.route('**/api/v1/setup', (r) =>
    r.request().method() === 'GET' ? r.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(A_FAIRE) }) : r.continue(),
  );
}

const titre = (page: Page) => page.getByRole('heading', { level: 1 });

test('C72 : setup fini, /#setup mène à la page de départ, coquille autour', async ({ page }) => {
  await connecter(page);
  // Un chargement neuf de la page à cette adresse (pas un simple changement de l'ancre).
  await page.goto('about:blank');
  await page.goto('/#setup');
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();
  await expect(page.getByRole('banner')).toBeVisible();
  await expect(page).not.toHaveURL(/#setup/);
  await expect(titre(page)).not.toHaveText('Set up Hangar');
});

test('C73 : setup fini ailleurs, le serveur répond 409 au jeton : « Hangar is already set up. » puis « Sign in »', async ({ page }) => {
  await setupAFaire(page);
  await page.goto('/');
  await expect(titre(page)).toHaveText('Set up Hangar');
  const reponse = page.waitForResponse((r) => r.url().endsWith('/api/v1/setup/session') && r.request().method() === 'POST');
  await page.getByLabel('Setup token').fill('jeton-quelconque-de-la-preuve-0123456789abcdef');
  await page.getByRole('button', { name: 'Start' }).click();
  const r = await reponse;
  expect(r.status()).toBe(409);
  expect((await r.json()).code).toBe('setup.finished');
  await expect(titre(page)).toHaveText('Hangar is already set up.');
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page).toHaveURL(/\/signin$/);
});

for (const adresse of ['/', '/browse/search', '/pas/de/page', '/#browse/search']) {
  test(`C71 : setup à faire, ${adresse} montre l'assistant seul, plein écran, à #setup`, async ({ page }) => {
    await setupAFaire(page);
    await page.goto(adresse);
    await expect(titre(page)).toHaveText('Set up Hangar');
    await expect(page).toHaveURL(/\/#setup$/);
    await expect(page.getByRole('banner')).toHaveCount(0);
    await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
  });
}

test('Bascule : un 503 setup.required pendant la navigation mène à l’assistant, à #setup', async ({ page }) => {
  await connecter(page);
  await expect(page.getByRole('navigation', { name: 'Main' })).toBeVisible();
  await setupAFaire(page);
  await page.route('**/api/v1/ui/state**', (r) =>
    r.fulfill({ status: 503, contentType: 'application/problem+json', body: JSON.stringify(SETUP_REQUIS) }),
  );
  await page.getByRole('button', { name: 'Reload data' }).click();
  await expect(titre(page)).toHaveText('Set up Hangar');
  await expect(page).toHaveURL(/\/#setup$/);
  await expect(page.getByRole('navigation', { name: 'Main' })).toHaveCount(0);
});
