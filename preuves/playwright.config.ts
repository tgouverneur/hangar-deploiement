import { defineConfig, devices } from '@playwright/test';

// Preuves d'écran : <F-…>/*.spec.ts, contre la pile (BASE_URL), par outils/rejouer-preuves.sh : toutes dans un seul
// conteneur (D-025), --workers 1 par défaut (en parallèle, les preuves se gênent) ; « // preuve: seule » en tête d'une
// preuve la joue après les autres, seule.
export default defineConfig({
  testDir: '.',
  testMatch: '*/*.spec.ts',
  outputDir: '.resultats',
  timeout: 30_000,
  retries: 0,
  workers: 1,
  reporter: [['line']],
  use: { baseURL: process.env['BASE_URL'], trace: 'off' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
});
