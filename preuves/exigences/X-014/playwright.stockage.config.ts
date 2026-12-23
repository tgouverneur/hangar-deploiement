import { defineConfig, devices } from '@playwright/test';

// Étape « Storage » de l'assistant sur une installation neuve (X-014) : jouée seulement par exigences/X-014/setup-stockage.py,
// contre l'installation d'essai qu'il monte (BASE_URL). Fichiers *.etape.ts : ni [rejouer-preuves] (*/*.spec.ts) ni la
// configuration de setup-securite.py (*.ecran.ts) ne les prennent.
export default defineConfig({
  testDir: '.',
  testMatch: 'setup-stockage.etape.ts',
  outputDir: '../../.resultats/x014s',
  timeout: 300_000,
  retries: 0,
  workers: 1,
  reporter: [['line']],
  use: { baseURL: process.env['BASE_URL'], trace: 'off' },
  projects: [{ name: 'chromium', use: { ...devices['Desktop Chrome'] } }],
});
