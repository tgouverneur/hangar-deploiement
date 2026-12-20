import { defineConfig, devices } from '@playwright/test';

// Preuves d'écran : <F-…>/*.spec.ts, une à une, contre la pile (BASE_URL), par outils/rejouer-preuves.sh.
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
