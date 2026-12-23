import { defineConfig, devices } from '@playwright/test';

// Étape « Formats » de l'assistant sur une installation neuve (X-014, F-FORMATS-090) : jouée seulement par
// exigences/F-FORMATS-090/setup-formats.py (passe « ecran »), contre l'installation d'essai qu'il monte (BASE_URL).
// Fichiers *.ecran.ts : jamais pris par [rejouer-preuves] (*/*.spec.ts).
export default defineConfig({
  testDir: '.',
  testMatch: '*.ecran.ts',
  outputDir: '../../.resultats/f-formats-090',
  timeout: 240_000,
  retries: 0,
  workers: 1,
  reporter: [['line']],
  use: { baseURL: process.env['BASE_URL'], trace: 'off' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
});
