// preuve: seule (réglages SAML et royaumes de la grappe changés puis remis)
// F-SECURITE-057, F-SECURITE-056 (RG-SECURITE-121 ; Q-SECURITE-012, cas C99 et C100) : les trois refus SAML gardés. Réglages
// SAML de la démonstration (Keycloak de la pile), les deux cases « valider la signature » décochées (false), royaume saml en
// usage. Le fournisseur mal réglé est simulé : la réponse est fabriquée ici, puis postée à POST /saml comme le ferait le
// navigateur.
// - C100, connexion lancée par le fournisseur : réponse sans demande de Hangar (sans RelayState, puis avec un RelayState
//   inconnu) : page « Sign-in not completed » (400), aucune session ;
// - C99 : demande réelle de Hangar (GET /saml, demande en attente lue dans la redirection vers Keycloak), réponse qui y
//   répond mais ne porte aucune signature : refusée (403) malgré les deux cases décochées, aucune session ; la demande est
//   consommée (rejouée : 400) ;
// - C100, assertion chiffrée : nouvelle demande, réponse avec une assertion chiffrée : refusée (403), aucune session.
// Aucun compte saml/ssouser n'est créé. Réglages et royaumes d'avant remis.
import { inflateRawSync } from 'node:zlib';
import { APIRequestContext, request } from '@playwright/test';
import { api, expect, test } from '../aide-ecrans';
import { remettreRoyaumes, royaumeSso } from '../aide-sso';

const NS = 'xmlns:samlp="urn:oasis:names:tc:SAML:2.0:protocol" xmlns:saml="urn:oasis:names:tc:SAML:2.0:assertion"';

/** Une demande SAML de Hangar en attente : son identifiant (ID de l'AuthnRequest) et son RelayState. */
async function demande(visiteur: APIRequestContext) {
  const r = await visiteur.get('/saml?returnTo=%2Fbrowse', { maxRedirects: 0 });
  let samlRequest: string | null;
  let relais: string | null;
  let xml: string;
  if (r.status() === 302) {
    const adresse = new URL(r.headers()['location']);
    expect(adresse.pathname).toMatch(/\/realms\/hangar\/protocol\/saml/);
    samlRequest = adresse.searchParams.get('SAMLRequest');
    relais = adresse.searchParams.get('RelayState');
    xml = inflateRawSync(Buffer.from(samlRequest ?? '', 'base64')).toString('utf8');
  } else {
    expect(r.status(), 'liaison POST : formulaire').toBe(200);
    const page = await r.text();
    samlRequest = /name="SAMLRequest" value="([^"]+)"/.exec(page)?.[1] ?? null;
    relais = /name="RelayState" value="([^"]+)"/.exec(page)?.[1] ?? null;
    xml = Buffer.from(samlRequest ?? '', 'base64').toString('utf8');
  }
  const id = /\sID="([^"]+)"/.exec(xml)?.[1];
  expect(id, 'identifiant de la demande').toBeTruthy();
  expect(relais, 'RelayState').toBeTruthy();
  return { id: id as string, relais: relais as string };
}

function reponse(enReponseA: string | null, chiffree: boolean) {
  const maintenant = new Date();
  const fin = new Date(maintenant.getTime() + 5 * 60_000).toISOString();
  const quand = maintenant.toISOString();
  const lien = enReponseA ? ` InResponseTo="${enReponseA}"` : '';
  const assertion = chiffree
    ? '<saml:EncryptedAssertion><xenc:EncryptedData xmlns:xenc="http://www.w3.org/2001/04/xmlenc#">'
      + '<xenc:CipherData><xenc:CipherValue>AAAA</xenc:CipherValue></xenc:CipherData></xenc:EncryptedData></saml:EncryptedAssertion>'
    : `<saml:Assertion ID="_a${Date.now()}" Version="2.0" IssueInstant="${quand}">`
      + '<saml:Subject><saml:NameID>ssouser</saml:NameID>'
      + `<saml:SubjectConfirmation Method="urn:oasis:names:tc:SAML:2.0:cm:bearer"><saml:SubjectConfirmationData${lien} NotOnOrAfter="${fin}"/>`
      + '</saml:SubjectConfirmation></saml:Subject>'
      + '<saml:AttributeStatement><saml:Attribute Name="username"><saml:AttributeValue>ssouser</saml:AttributeValue></saml:Attribute>'
      + '</saml:AttributeStatement></saml:Assertion>';
  const xml = `<samlp:Response ${NS} ID="_r${Date.now()}" Version="2.0" IssueInstant="${quand}"${lien}>`
    + '<samlp:Status><samlp:StatusCode Value="urn:oasis:names:tc:SAML:2.0:status:Success"/></samlp:Status>'
    + assertion + '</samlp:Response>';
  return Buffer.from(xml, 'utf8').toString('base64');
}

async function poster(visiteur: APIRequestContext, champs: Record<string, string>, statut: number, texte: string) {
  const r = await visiteur.post('/saml', { form: champs, maxRedirects: 0 });
  const page = await r.text();
  expect(r.status(), page).toBe(statut);
  expect(page).toContain('Sign-in not completed');
  expect(page).toContain(texte);
  expect(r.headers()['set-cookie'] ?? '', 'aucun cookie de session posé').not.toMatch(/SESSION|HANGAR/i);
  const s = await (await visiteur.get('/api/v1/session')).json();
  expect(s.authenticated, 'aucune session ouverte').toBe(false);
}

test('SAML : réponse non signée, connexion lancée par le fournisseur et assertion chiffrée refusées (C99, C100)', async () => {
  test.setTimeout(120_000);
  const ctx = await api();
  const reglages = await (await ctx.get('/api/v1/security/saml')).json();
  const r = await ctx.put('/api/v1/security/saml', {
    headers: ctx.xsrf, data: { ...reglages, validateResponseSignature: false, validateAssertionSignature: false },
  });
  expect(r.status(), await r.text()).toBe(200);
  const avant = await royaumeSso(ctx, 'saml');
  const visiteur = await request.newContext({ baseURL: process.env['BASE_URL'] });
  try {
    expect((await (await ctx.get('/api/v1/security/saml')).json()).validateAssertionSignature).toBe(false);

    // C100 : connexion lancée par le fournisseur (aucune demande de Hangar en attente).
    await poster(visiteur, { SAMLResponse: reponse(null, false) }, 400, 'did not start from Hangar');
    await poster(visiteur, { SAMLResponse: reponse('_inconnue', false), RelayState: 'etat-inconnu-de-hangar' }, 400,
      'expired or was already used');

    // C99 : réponse à une vraie demande, sans aucune signature, cases décochées.
    const d1 = await demande(visiteur);
    await poster(visiteur, { SAMLResponse: reponse(d1.id, false), RelayState: d1.relais }, 403,
      'Neither the response nor the assertion is signed by the identity provider.');
    await poster(visiteur, { SAMLResponse: reponse(d1.id, false), RelayState: d1.relais }, 400, 'expired or was already used');

    // C100 : assertion chiffrée, en réponse à une vraie demande.
    const d2 = await demande(visiteur);
    await poster(visiteur, { SAMLResponse: reponse(d2.id, true), RelayState: d2.relais }, 403,
      'Encrypted assertions are not supported');

    expect((await ctx.get('/api/v1/security/users/saml/ssouser')).status(), 'aucune copie locale créée').toBe(404);
  } finally {
    await visiteur.dispose();
    await ctx.put('/api/v1/security/saml', { headers: ctx.xsrf, data: reglages });
    await remettreRoyaumes(ctx, avant);
    await ctx.dispose();
  }
});
