import { Page } from '@playwright/test';

/**
 * Aides des preuves de la coquille (rattrapage E). `reglagesEcran` change, dans ce navigateur seulement, les réglages de
 * l'interface que l'écran reçoit dans son état (GET /ui/state, clé uiSettings) : un délai d'inactivité d'une minute ou le
 * débogage interdit se jouent ainsi sans toucher la capacité « Interface settings » de la pile, commune à toutes les
 * preuves. Le serveur, lui, est prouvé par l'API (F-COQUILLE-012).
 */
export async function reglagesEcran(page: Page, valeurs: Record<string, unknown>) {
  await page.route('**/api/v1/ui/state**', async (r) => {
    const reponse = await r.fetch();
    const corps = await reponse.json();
    if (corps?.values?.uiSettings) corps.values.uiSettings = { ...corps.values.uiSettings, ...valeurs };
    await r.fulfill({ response: reponse, json: corps });
  });
}
