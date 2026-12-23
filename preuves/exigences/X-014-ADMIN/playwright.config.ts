import { defineConfig, devices } from '@playwright/test';

// Assistant de setup sur une installation neuve, partie ADMIN (X-014, X-017) : joué seulement par
// exigences/X-014-ADMIN/setup-admin.py, contre l'installation d'essai qu'il monte (BASE_URL). Fichiers *.ecran.ts :
// jamais pris par [rejouer-preuves] (*/*.spec.ts).
export default defineConfig({
  testDir: '.',
  testMatch: 'assistant-admin.ecran.ts',
  outputDir: '../../.resultats/x014a',
  timeout: 300_000,
  retries: 0,
  workers: 1,
  reporter: [['line']],
  use: { baseURL: process.env['BASE_URL'], trace: 'off' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
});
