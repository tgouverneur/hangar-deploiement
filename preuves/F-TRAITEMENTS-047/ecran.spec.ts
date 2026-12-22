// preuve: seule (état commun de la pile : tâches uniques du plan de réparation, lancées)
// F-TRAITEMENTS-047 : formulaires des deux tâches du plan de réparation sur la pile, servis par le serveur (RG-TRAITEMENTS-077 à
// RG-TRAITEMENTS-079 ; cas T58, T59 ; travail de STOCKAGE, F-STOCKAGE-070). Tâches de la démonstration ([demo], qui précède le
// rejeu) : « Prepare repair plan » (demo-raw, 30 dernières minutes) et « Apply repair plans ». À l'écran :
// - « Prepare repair plan » : avertissement en tête, « Period » en « Recent period » (Days, Hours, Minutes), fréquence masquée, « On demand » ;
//   lancée par « Start now », son dernier résultat (« Succeeded », et « plan ready to apply » si le serveur a préparé un plan) ;
// - « Apply repair plans » : avertissement, bloc « Repair plan » aux nombres du serveur (GET /repair-plans/summary), puis, sous
//   « Prepared with », la période et le dépôt de la tâche de préparation ;
// - le choix du type de tâche ne propose plus ces deux types : une seule tâche de chaque peut exister (T58).
// Rien n'est créé ni retiré : la préparation ne modifie rien (RG-STOCKAGE-095) ; l'application n'est pas lancée ici
// (F-STOCKAGE-070, plan.hurl).
import { api, connecter, expect, test } from '../aide-ecrans';

const AVERTISSEMENT = 'Use this task to list the differences between the stored files and the database.';

test('Plan de réparation : préparer depuis l’écran, puis le bloc « Repair plan » de l’application', async ({ page }) => {
  test.setTimeout(120_000);
  const ctx = await api();
  try {
    const une = async (kind: string) => {
      const lu = await (await ctx.get(`/api/v1/tasks?kind=${kind}`)).json();
      expect(lu.items, `tâche ${kind} de la démonstration`).toHaveLength(1);
      return lu.items[0] as { id: string; name: string };
    };
    const preparer = await une('repair-plan.prepare');
    const appliquer = await une('repair-plan.apply');

    await connecter(page);
    await page.goto(`/operations/tasks/${preparer.id}`);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText(preparer.name);
    await page.getByRole('tab', { name: 'Settings' }).click();
    await expect(page.getByText(AVERTISSEMENT).first()).toBeVisible();
    await expect(page.getByRole('combobox', { name: 'Period' })).toHaveValue('recent');
    await expect(page.getByRole('combobox', { name: 'Period' }).locator('option')).toHaveText(['Recent period', 'Between two dates']);
    await expect(page.getByLabel('Minutes')).toHaveValue('30');
    await expect(page.getByLabel('Days')).toBeVisible();
    await expect(page.getByLabel('Hours')).toBeVisible();
    // Fréquence masquée, forcée à « On demand » (RG-TRAITEMENTS-077) : aucun choix de fréquence dans les réglages.
    await expect(page.getByRole('combobox', { name: 'Frequency' })).toHaveCount(0);

    await page.getByRole('tab', { name: 'Overview' }).click();
    await expect(page.locator('dt:text-is("Frequency") + dd')).toHaveText('On demand');
    const avant = (await (await ctx.get(`/api/v1/tasks/${preparer.id}`)).json()).lastRun?.startedAt ?? null;
    await page.getByRole('button', { name: 'Start now' }).click();
    await page.getByRole('dialog').getByRole('button', { name: 'Start now' }).click();
    await expect(page.locator('hds-alert.app-notice')).toContainText('has been started.');
    // Le dernier résultat se lit après « Reload data » (la fiche ne se relit pas seule, comme F-TRAITEMENTS-009).
    const resultat = page.locator('dt:text-is("Last outcome") + dd');
    let prete: any;
    await expect(async () => {
      prete = await (await ctx.get(`/api/v1/tasks/${preparer.id}`)).json();
      expect(prete.state).toBe('scheduled');
      expect(prete.lastRun?.startedAt ?? null).not.toBe(avant);
    }).toPass({ timeout: 60_000, intervals: [500] });
    expect(prete.lastRun.outcome).toBe('succeeded');
    await expect(async () => {
      await page.getByRole('button', { name: 'Reload data' }).click();
      await expect(resultat).toContainText('Succeeded', { timeout: 1000 });
    }).toPass({ timeout: 20_000 });
    // « plan ready to apply » suit planReady du serveur : vrai seulement si la préparation a relevé un écart (une pile
    // saine n'en a pas ; un plan réel est préparé par F-STOCKAGE-070/plan.hurl).
    if (prete.lastRun.planReady) await expect(resultat).toContainText('plan ready to apply');
    else await expect(resultat).not.toContainText('plan ready to apply');

    const resume = await (await ctx.get('/api/v1/repair-plans/summary')).json();
    await page.goto(`/operations/tasks/${appliquer.id}`);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText(appliquer.name);
    await page.getByRole('tab', { name: 'Settings' }).click();
    await expect(page.getByText(AVERTISSEMENT).first()).toBeVisible();
    const bloc = page.getByRole('region', { name: 'Repair plan' });
    await expect(bloc.getByRole('heading', { name: 'Repair plan' })).toBeVisible();
    const valeur = (libelle: string) => bloc.locator(`dt:text-is("${libelle}") + dd`).first();
    await expect(valeur('Plans')).toHaveText(String(resume.plans));
    await expect(valeur('Stores')).toHaveText(String(resume.stores));
    await expect(valeur('Repositories')).toHaveText(String(resume.repositories));
    expect(resume.plans).toBeGreaterThanOrEqual(0);
    await expect(valeur('From')).not.toHaveText('');
    await expect(bloc.getByText('Prepared with')).toBeVisible();
    await expect(bloc.locator('dd', { hasText: 'demo-raw' })).toHaveCount(1);

    // Les deux types existent déjà : ni l'un ni l'autre n'est proposé à la création (T58).
    await page.goto('/operations/tasks/new');
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Choose a task kind');
    await expect(page.getByRole('link', { name: 'Storage - delete temporary files' })).toBeVisible();
    await expect(page.getByRole('link', { name: 'Prepare repair plan' })).toHaveCount(0);
    await expect(page.getByRole('link', { name: 'Apply repair plans' })).toHaveCount(0);
  } finally {
    await ctx.dispose();
  }
});
