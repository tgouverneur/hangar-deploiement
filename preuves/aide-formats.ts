import { createHash } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import { request } from '@playwright/test';
import { expect } from './aide-ecrans';
import { Api, basic, depot, vu } from './aide-depots';

/**
 * Aides des preuves qui déposent par le protocole d'un format (comme le client officiel), pour vérifier que CONTENU voit ce
 * contenu (D-023, F-CONTENU-027 à -030). Envois : npm publish (PUT du document et de l'archive), twine (API d'envoi
 * historique), ChartMuseum (helm), docker push (OCI distribution, sur le port propre du dépôt, publié par la pile à
 * HANGAR_PORT_DOCKER_DEBUT + port - 18000 ; variable passée par outils/rejouer-preuves.sh).
 */

function entete(nom: string, taille: number) {
  const h = Buffer.alloc(512, 0);
  const ecrire = (texte: string, debut: number, long: number) => h.write(texte.slice(0, long), debut, 'utf8');
  ecrire(nom, 0, 100);
  ecrire('0000644\0', 100, 8);
  ecrire('0000000\0', 108, 8);
  ecrire('0000000\0', 116, 8);
  ecrire(taille.toString(8).padStart(11, '0') + '\0', 124, 12);
  ecrire('00000000000\0', 136, 12);
  ecrire('        ', 148, 8);
  ecrire('0', 156, 1);
  ecrire('ustar\0', 257, 6);
  ecrire('00', 263, 2);
  let somme = 0;
  for (const o of h) somme += o;
  ecrire(somme.toString(8).padStart(6, '0') + '\0 ', 148, 8);
  return h;
}

/** Archive .tar.gz (fichiers texte). */
export function tarGz(fichiers: Record<string, string>) {
  const parts: Buffer[] = [];
  for (const [nom, texte] of Object.entries(fichiers)) {
    const b = Buffer.from(texte);
    parts.push(entete(nom, b.length), b, Buffer.alloc((512 - (b.length % 512)) % 512, 0));
  }
  parts.push(Buffer.alloc(1024, 0));
  return gzipSync(Buffer.concat(parts));
}

const sha = (algo: string, b: Buffer) => createHash(algo).update(b).digest('hex');

/** Dépôt hosted d'un format (npm, pypi, helm, docker) ; rend son nom une fois servi. */
export async function hosted(ctx: Api, nom: string, format: string) {
  const corps: Record<string, unknown> = { name: nom, format, kind: 'hosted', online: true,
    storage: { name: 'default', checkContentType: false }, hosted: { uploadPolicy: 'ALLOW' } };
  if (format === 'docker') corps['docker'] = {};
  await depot(ctx, corps);
  await vu(ctx, nom);
  return nom;
}

/** npm publish : document du paquet et archive en pièce jointe. */
export async function publierNpm(ctx: Api, depot: string, paquet: { name: string; version: string; description: string;
  keywords: string[]; license: string; author: string }) {
  const pj = { ...paquet, main: 'index.js' };
  const tgz = tarGz({ 'package/package.json': JSON.stringify(pj), 'package/index.js': 'module.exports = 1;\n' });
  const fichier = `${paquet.name}-${paquet.version}.tgz`;
  const doc = { _id: paquet.name, name: paquet.name, description: paquet.description, 'dist-tags': { latest: paquet.version },
    versions: { [paquet.version]: { ...pj, _id: `${paquet.name}@${paquet.version}`,
      dist: { shasum: sha('sha1', tgz), tarball: `${process.env['BASE_URL']}/repository/${depot}/${paquet.name}/-/${fichier}` } } },
    _attachments: { [fichier]: { content_type: 'application/octet-stream', data: tgz.toString('base64'), length: tgz.length } } };
  const r = await ctx.put(`/repository/${depot}/${paquet.name}`, { headers: basic(), data: doc });
  expect([200, 201], await r.text()).toContain(r.status());
}

/** twine upload (API d'envoi historique de PyPI). */
export async function envoyerPypi(ctx: Api, depot: string, nom: string, version: string, resume: string) {
  const roue = Buffer.from(`roue ${nom} ${version}`);
  const r = await ctx.post(`/repository/${depot}/`, { headers: basic(), multipart: {
    ':action': 'file_upload', protocol_version: '1', name: nom, version, metadata_version: '2.1', filetype: 'bdist_wheel',
    pyversion: 'py3', summary: resume, sha256_digest: sha('sha256', roue),
    content: { name: `${nom.replace(/-/g, '_')}-${version}-py3-none-any.whl`, mimeType: 'application/octet-stream', buffer: roue } } });
  expect(r.status(), await r.text()).toBe(200);
}

/** Envoi d'un chart par l'API ChartMuseum. */
export async function envoyerHelm(ctx: Api, depot: string, nom: string, version: string) {
  const tgz = tarGz({ [`${nom}/Chart.yaml`]: `apiVersion: v2\nname: ${nom}\nversion: ${version}\ndescription: Preuve\n` });
  const r = await ctx.post(`/repository/${depot}/api/charts`, { headers: { ...basic(), 'Content-Type': 'application/octet-stream' },
    data: tgz });
  expect(r.status(), await r.text()).toBe(201);
}

/** docker push d'une image d'une couche (manifeste Docker V2 Schema 2), sur le port publié du dépôt. */
export async function pousserDocker(ctx: Api, depot: string, image: string, etiquette: string) {
  const conf = await (await ctx.get(`/api/v1/repositories/${depot}`)).json();
  const debut = Number(process.env['HANGAR_PORT_DOCKER_DEBUT'] ?? '18000');
  const port = debut + Number(conf.docker.port) - 18000;
  const d = await request.newContext({ baseURL: `http://127.0.0.1:${port}`, extraHTTPHeaders: basic() });
  const blob = async (b: Buffer) => {
    const digest = `sha256:${sha('sha256', b)}`;
    const debutEnvoi = await d.post(`/v2/${image}/blobs/uploads/`);
    expect(debutEnvoi.status(), await debutEnvoi.text()).toBe(202);
    const lieu = debutEnvoi.headers()['location'];
    const fin = await d.put(`${lieu}${lieu.includes('?') ? '&' : '?'}digest=${encodeURIComponent(digest)}`,
      { headers: { 'Content-Type': 'application/octet-stream' }, data: b });
    expect(fin.status(), await fin.text()).toBe(201);
    return { digest, size: b.length };
  };
  const couche = await blob(tarGz({ 'preuve.txt': `${image}:${etiquette}\n` }));
  const config = await blob(Buffer.from(JSON.stringify({ architecture: 'amd64', os: 'linux',
    rootfs: { type: 'layers', diff_ids: [couche.digest] }, config: {} })));
  const manifeste = { schemaVersion: 2, mediaType: 'application/vnd.docker.distribution.manifest.v2+json',
    config: { mediaType: 'application/vnd.docker.container.image.v1+json', ...config },
    layers: [{ mediaType: 'application/vnd.docker.image.rootfs.diff.tar.gzip', ...couche }] };
  const m = await d.put(`/v2/${image}/manifests/${etiquette}`, {
    headers: { 'Content-Type': 'application/vnd.docker.distribution.manifest.v2+json' }, data: Buffer.from(JSON.stringify(manifeste)) });
  expect(m.status(), await m.text()).toBe(201);
  await d.dispose();
  return couche.digest;
}
