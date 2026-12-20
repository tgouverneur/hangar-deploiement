// F-ADMIN-045 : persistance et application des niveaux (RG-ADMIN-039, RG-ADMIN-040) : une surcharge est enregistrée en base
// (export logging_overrides du support ZIP) et appliquée par les deux instances en 5 s : avec
// org.springframework.web.servlet.PageNotFound à ERROR, une adresse inconnue de l'API n'écrit plus son avertissement dans hangar.log,
// sur aucune instance ; remise par défaut, il revient sur les deux.
import { api, expect, test, unique } from '../aide-ecrans';
import { archive, journaux } from '../aide-admin';

const LOGGER = 'org.springframework.web.servlet.PageNotFound';
const attendre = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

test('Niveaux : enregistrés et appliqués par toutes les instances', async () => {
  test.setTimeout(90_000);
  const ctx = await api();
  const frapper = async (chemin: string) => { for (let i = 0; i < 6; i++) await ctx.post(`/api/v1/${chemin}`, { headers: ctx.xsrf }); };
  expect((await ctx.post('/api/v1/log-levels', { headers: ctx.xsrf, data: { name: LOGGER, level: 'ERROR' } })).status()).toBe(200);
  let tu: string, revenu: string;
  try {
    const { entrees } = await archive(ctx, { configuration: true });
    expect(JSON.parse(entrees.get('work/db/logging_overrides.json')!.toString())).toEqual(
      expect.arrayContaining([{ nom: LOGGER, niveau: 'ERROR' }]));
    await attendre(5000);
    tu = unique('preuve-niveau-tu');
    await frapper(tu);
  } finally {
    expect((await ctx.delete(`/api/v1/log-levels/${LOGGER}`, { headers: ctx.xsrf })).status()).toBeLessThan(300);
  }
  await attendre(5000);
  revenu = unique('preuve-niveau-revenu');
  await frapper(revenu);
  const requetes = await journaux(ctx, 'request.log');
  const principal = await journaux(ctx, 'hangar.log');
  expect(requetes.size).toBe(2);
  for (const [instance, r] of requetes) {
    expect(r, `${instance} a reçu les requêtes`).toContain(`/api/v1/${tu} `);
    expect(r).toContain(`/api/v1/${revenu} `);
    expect(principal.get(instance), `${instance} : niveau ERROR appliqué`).not.toContain(`No mapping for POST /api/v1/${tu}`);
    expect(principal.get(instance), `${instance} : niveau par défaut remis`).toContain(`No mapping for POST /api/v1/${revenu}`);
  }
  await ctx.dispose();
});
