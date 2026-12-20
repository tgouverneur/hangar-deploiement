import { APIRequestContext, Page, expect } from '@playwright/test';

/**
 * Aides des preuves des modules de la vague 3 (DEPOTS, FORMATS, CONTENU), contre la vraie pile. Une donnée créée par une
 * preuve porte un nom unique et est supprimée à la fin. La configuration d'un dépôt est vue par toutes les instances en
 * 5 s au plus (D-009) : `vu` attend qu'un dépôt réponde sur /repository/.
 */
export type Api = APIRequestContext & { xsrf: Record<string, string> };

export const titre = (page: Page) => page.getByRole('heading', { level: 1 });
export const avis = (page: Page) => page.locator('hds-alert.app-notice');
export const menu = (page: Page) => page.getByRole('navigation', { name: 'Main' });
export const liste = (page: Page, nom: string) => page.locator(`hds-select[name="${nom}"] select`);
export const champ = (page: Page, nom: string) => page.locator(`hds-text-field[name="${nom}"]`).locator('input, textarea');

/** Crée un dépôt par l'API ; rend son nom. */
export async function depot(ctx: Api, corps: Record<string, unknown>) {
  const r = await ctx.post('/api/v1/repositories', { headers: ctx.xsrf, data: corps });
  expect(r.status(), await r.text()).toBe(201);
  return corps['name'] as string;
}

export function rawHosted(nom: string) {
  return { name: nom, format: 'raw', kind: 'hosted', online: true, storage: { name: 'default', checkContentType: false },
    hosted: { uploadPolicy: 'ALLOW' }, raw: { contentDisposition: 'INLINE' } };
}

export async function supprimer(ctx: Api, chemin: string) {
  await ctx.delete(chemin, { headers: ctx.xsrf });
}

/** Attend (5 s au plus, D-009) que le dépôt soit servi par l'instance qui répond. */
export async function vu(ctx: Api, nom: string) {
  for (let i = 0; i < 30; i++) {
    const r = await ctx.get(`/repository/${nom}/?describe=json`);
    if (!(await r.text()).includes('No repository with this name')) return;
    await new Promise((ok) => setTimeout(ok, 200));
  }
  throw new Error(`dépôt ${nom} pas vu en 6 s`);
}

/** En-tête Basic du compte de démonstration : les clients des formats (mvn, curl, pip…) s'identifient ainsi sur /repository/. */
export function basic(qui = process.env['HANGAR_UTILISATEUR'] ?? 'admin', mdp = process.env['HANGAR_MOT_DE_PASSE'] ?? '') {
  return { Authorization: `Basic ${Buffer.from(`${qui}:${mdp}`).toString('base64')}` };
}

export function mavenHosted(nom: string, politique = 'RELEASE') {
  return { name: nom, format: 'maven2', kind: 'hosted', online: true, storage: { name: 'default', checkContentType: false },
    hosted: { uploadPolicy: 'ALLOW_ONCE' }, maven: { versionPolicy: politique, layoutPolicy: 'STRICT', contentDisposition: 'INLINE' } };
}

/** Envoi raw par l'API d'envoi de CONTENU (celle de l'écran Upload). */
export async function envoiRaw(ctx: Api, depot: string, dossier: string, nom: string, texte: string) {
  const r = await ctx.post(`/api/v1/components?repository=${depot}`, { headers: ctx.xsrf, multipart: {
    'raw.directory': dossier, 'raw.asset1': { name: nom, mimeType: 'text/plain', buffer: Buffer.from(texte) }, 'raw.asset1.filename': nom } });
  expect(r.status(), await r.text()).toBe(201);
}

/** Envoi maven (jar et POM généré) par l'API d'envoi de CONTENU. */
export async function envoiMaven(ctx: Api, depot: string, g: string, a: string, v: string) {
  const r = await ctx.post(`/api/v1/components?repository=${depot}`, { headers: ctx.xsrf, multipart: {
    'maven2.groupId': g, 'maven2.artifactId': a, 'maven2.version': v, 'maven2.generate-pom': 'true', 'maven2.packaging': 'jar',
    'maven2.asset1': { name: `${a}-${v}.jar`, mimeType: 'application/java-archive', buffer: Buffer.from('PK\u0003\u0004preuve') },
    'maven2.asset1.extension': 'jar' } });
  expect(r.status(), await r.text()).toBe(201);
}

/** Lignes du journal d'audit des deux instances (audit/audit.log) qui contiennent `texte`. Capacité « Audit trail » active. */
export async function audit(ctx: Api, texte: string) {
  const instances = (await (await ctx.get('/api/v1/logs/instances')).json()).items as { id: string }[];
  let tout = '';
  for (const i of instances) {
    const r = await ctx.get(`/api/v1/logs/instances/${i.id}/files/content?name=audit/audit.log&last=102400`);
    expect(r.status()).toBe(200);
    tout += (await r.text()) + '\n';
  }
  return tout.split('\n').filter((l) => l.includes(texte)).map((l) => JSON.parse(l));
}
