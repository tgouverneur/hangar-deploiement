// F-ADMIN-005 : serveur de courriel en lecture seule (RG-ADMIN-003) : un utilisateur qui n'a que le droit de lire les
// réglages (privilège demo-settings-read de la démonstration, dans un rôle créé pour l'essai) voit la configuration en
// phrases, sans champ, sans « Save » ni « Send test » ; le serveur lui refuse la modification (403). Utilisateur et rôle
// supprimés à la fin.
import { api, connecter, expect, test, unique } from '../aide-ecrans';

test('Email server : lecture seule pour le droit de lecture des réglages', async ({ page }) => {
  const ctx = await api();
  const role = unique('lecteur-reglages');
  const qui = unique('lecteur');
  expect((await ctx.post('/api/v1/security/roles', { headers: ctx.xsrf, data: {
    id: role, name: role, description: 'Lecture des réglages', source: 'local', privileges: ['demo-settings-read'], roles: [] } })).status()).toBe(201);
  try {
    expect((await ctx.post('/api/v1/security/local-users', { headers: ctx.xsrf, data: {
      userId: qui, firstName: 'Lecteur', lastName: 'Reglages', email: 'lecteur@example.org', status: 'active',
      password: 'preuve-preuve', roles: [role] } })).status()).toBe(201);
    await connecter(page, qui, 'preuve-preuve', '/settings/email');
    await expect(page).toHaveURL(/\/settings\/email/);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Email server');
    await expect(page.getByText('You can view these settings but not change them. Ask an administrator for access.')).toBeVisible();
    await expect(page.getByText('mailpit', { exact: false }).first()).toBeVisible();
    await expect(page.getByRole('textbox')).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Save' })).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Send test' })).toHaveCount(0);
    const xsrf = (await page.context().cookies()).find((c) => c.name === 'XSRF-TOKEN')!.value;
    const refus = await page.request.put('/api/v1/email', { headers: { 'X-XSRF-TOKEN': xsrf }, data: {
      enabled: false, host: 'localhost', port: 25, fromAddress: 'hangar@example.org', subjectPrefix: null, username: null, password: null,
      startTlsEnabled: false, startTlsRequired: false, sslOnConnectEnabled: false, sslCheckServerIdentityEnabled: false, useTruststore: false } });
    expect(refus.status()).toBe(403);
  } finally {
    await ctx.delete(`/api/v1/security/users/local/${qui}`, { headers: ctx.xsrf });
    await ctx.delete(`/api/v1/security/roles/${role}`, { headers: ctx.xsrf });
  }
  expect((await (await ctx.get('/api/v1/email')).json()).host).toBe('mailpit');
  await ctx.dispose();
});
