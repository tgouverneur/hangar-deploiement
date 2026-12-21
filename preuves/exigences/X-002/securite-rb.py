"""X-002, rattrapage B, SECURITE (certificats, jetons utilisateur, royaumes) : les deux instances appelées directement, sur le
réseau interne. python securite-rb.py <mot de passe admin>. Code 0 si tout passe.

- un certificat de confiance ajouté sur une instance est lu par l'autre, qui le dit « déjà approuvé » ; retiré par l'autre, la
  première ne le connaît plus (RG-SECURITE-093, RG-SECURITE-104 ; la recréation du contexte TLS n'est pas observable sans
  serveur TLS dans la pile) ;
- les réglages des jetons changés sur une instance sont vus par l'autre en 5 s (D-009) ;
- un jeton obtenu sur une instance s'authentifie sur l'autre ; réinitialisé par l'administrateur sur l'une, refusé par l'autre
  en 5 s ; royaume « user-token » retiré sur l'une, le jeton est refusé par l'autre en 5 s, puis accepté quand il revient.
Certificat fictif auto-signé de preuve-securite.example.org (RFC 2606). État de la démonstration remis à la fin.
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = sys.argv[1]
PEM = "-----BEGIN CERTIFICATE-----\nMIIB6TCCAY+gAwIBAgIUO2Ov3yBovG8xiIDykCbz0+5KH1swCgYIKoZIzj0EAwIw\nSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUub3JnMRAwDgYDVQQK\nDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMB4XDTI2MTIyMDIzNDE1MFoXDTM2\nMTIxNzIzNDE1MFowSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUu\nb3JnMRAwDgYDVQQKDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMFkwEwYHKoZI\nzj0CAQYIKoZIzj0DAQcDQgAEAJRFgjitjN3LEI7s6twPZmIoGp2avL552BITrQgN\nUnP14Ij+Ur4ptkUJkSzdK0jOWqfb2xOv2+nFzYMVZuYAcqNTMFEwHQYDVR0OBBYE\nFAOdKrqYF41izepMTE6uSqaSQNLLMB8GA1UdIwQYMBaAFAOdKrqYF41izepMTE6u\nSqaSQNLLMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIgEYDgZ0BZ\nYPJaM/jUpZJbXfYrpQU5OM9I6je4aqSvx7ICIQCgaVaOw/tIuikaL7dg4QxWJeD/\nX8yRWTVbfRoCg6h23w==\n-----END CERTIFICATE-----\n"
ID = 'c420363a97f93d0a7922522a784c65dbdec032a9'
ok = ko = 0


def basic(u, p):
    return 'Basic ' + base64.b64encode(f'{u}:{p}'.encode()).decode()


ADMIN = basic('admin', P)


def api(i, m, path, body=None, auth=ADMIN):
    h = {'Authorization': auth, 'Accept': 'application/json'}
    if body is not None:
        h['Content-Type'] = 'application/json'
    r = urllib.request.Request(API[i] + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    txt = resp.read()
    try:
        return code, json.loads(txt or b'{}')
    except ValueError:
        return code, {}


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})')
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}')


def attendre(lib, attendu, f, limite=5.0):
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.2)
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


DEMO = {'enabled': True, 'protectRepositories': False, 'expirationEnabled': True, 'expirationDays': 90}
api(1, 'DELETE', f'/security/certificates/{ID}')
try:
    # Certificats.
    verif('certificat ajouté (instance 1)', api(1, 'POST', '/security/certificates', {'pem': PEM})[0], 201)
    verif("certificat lu par l'instance 2", api(2, 'GET', f'/security/certificates/{ID}')[0], 200)
    verif("« déjà approuvé » pour l'instance 2", api(2, 'POST', '/security/certificates/preview-pem', {'pem': PEM})[1].get('alreadyTrusted'), True)
    verif('certificat retiré (instance 2)', api(2, 'DELETE', f'/security/certificates/{ID}')[0], 204)
    verif("certificat inconnu de l'instance 1", api(1, 'GET', f'/security/certificates/{ID}')[0], 404)

    # Réglages des jetons.
    verif('réglages : 77 jours (instance 1)', api(1, 'PUT', '/security/user-tokens/settings', dict(DEMO, expirationDays=77))[0], 200)
    attendre("77 jours vus par l'instance 2", 77, lambda: api(2, 'GET', '/security/user-tokens/settings')[1].get('expirationDays'))
    verif('réglages de la démonstration (instance 2)', api(2, 'PUT', '/security/user-tokens/settings', DEMO)[0], 200)
    verif('royaumes local et user-token (instance 1)', api(1, 'PUT', '/security/realms', {'active': ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role']})[0], 200)

    # Jeton d'un utilisateur.
    u = f'x002-j-{uuid.uuid4().hex[:8]}'
    MDPU = uuid.uuid4().hex  # mot de passe d'essai tiré à chaque passage
    role = f'x002-rj-{uuid.uuid4().hex[:8]}'
    verif('rôle « mon jeton »', api(1, 'POST', '/security/roles', {'id': role, 'name': role, 'description': 'X-002', 'source': 'local',
          'privileges': ['hangar-usertoken-current-read'], 'roles': []})[0], 201)
    verif('utilisateur créé', api(1, 'POST', '/security/local-users', {'userId': u, 'firstName': 'Essai', 'lastName': 'Grappe',
          'email': 'grappe@example.org', 'status': 'active', 'password': MDPU, 'roles': [role]})[0], 201)
    lui = basic(u, MDPU)
    time.sleep(5.5)
    c, t = api(1, 'POST', '/ui/password-confirmations', {'username': u, 'password': MDPU}, lui)
    verif('ticket de confirmation (instance 1)', c, 201)
    c, j = api(1, 'POST', '/security/account/token/reveal', {'ticket': t.get('ticket', '')}, lui)
    verif('jeton créé (instance 1)', c, 201)
    jeton = basic(j.get('nameCode', ''), j.get('passCode', ''))
    verif("jeton accepté par l'instance 2", api(2, 'GET', '/security/account', auth=jeton)[1].get('userId'), u)
    verif('jeton réinitialisé (instance 2)', api(2, 'DELETE', f'/security/users/local/{u}/token')[0], 204)
    attendre("jeton refusé par l'instance 1", 401, lambda: api(1, 'GET', '/security/account', auth=jeton)[0])

    c, t = api(2, 'POST', '/ui/password-confirmations', {'username': u, 'password': MDPU}, lui)
    c, j = api(2, 'POST', '/security/account/token/reveal', {'ticket': t.get('ticket', '')}, lui)
    verif('nouveau jeton (instance 2)', c, 201)
    jeton = basic(j.get('nameCode', ''), j.get('passCode', ''))
    verif("nouveau jeton accepté par l'instance 1", api(1, 'GET', '/security/account', auth=jeton)[0], 200)
    verif('royaume user-token retiré (instance 1)', api(1, 'PUT', '/security/realms', {'active': ['local-authenticating']})[0], 200)
    attendre("jeton refusé par l'instance 2", 401, lambda: api(2, 'GET', '/security/account', auth=jeton)[0])
    verif('royaume user-token remis (instance 2)', api(2, 'PUT', '/security/realms', {'active': ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role']})[0], 200)
    attendre("jeton accepté par l'instance 1", 200, lambda: api(1, 'GET', '/security/account', auth=jeton)[0])
    api(1, 'DELETE', f'/security/users/local/{u}')
    api(1, 'DELETE', f'/security/roles/{role}')
finally:
    api(1, 'PUT', '/security/user-tokens/settings', DEMO)
    api(1, 'PUT', '/security/realms', {'active': ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role']})
    api(1, 'DELETE', f'/security/certificates/{ID}')

print(f'{ok} OK, {ko} échec(s)')
sys.exit(1 if ko else 0)
