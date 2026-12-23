import { defineConfig, devices } from '@playwright/test';

// Assistant de setup sur une installation neuve, étape « Default repositories » (X-014, F-DEPOTS-151) : joué seulement par
// exigences/X-014/setup-depots.py (passe « ecran »), contre l'installation d'essai qu'il monte (BASE_URL). Nom en
// *.depots.ts : jamais pris par [rejouer-preuves] (*/*.spec.ts) ni par une autre configuration d'exigences (*.ecran.ts).
export default defineConfig({
  testDir: '.',
  testMatch: 'depots-setup.depots.ts',
  outputDir: '../../.resultats/x014-depots',
  timeout: 240_000,
  retries: 0,
  workers: 1,
  reporter: [['line']],
  use: { baseURL: process.env['BASE_URL'], trace: 'off' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
});
