"""X-002, rattrapage E, SECURITE (annuaires LDAP, rôle par défaut) : les deux instances appelées directement, sur le réseau
interne. python securite-re.py <mot de passe admin> <mot de passe des utilisateurs de l'annuaire de démonstration>.
Code 0 si tout passe. Mots de passe jamais affichés.

- un annuaire créé sur une instance est lu par l'autre ; renommé par l'autre, la première voit le nouveau nom ; remis en tête
  par l'une, l'ordre est celui de l'autre ; supprimé par l'autre, la première ne le connaît plus (RG-SECURITE-107 à 112) ;
- ldapuser (OpenLDAP de la pile) s'authentifie sur chacune des deux instances (F-SECURITE-042) ; mauvais mot de passe : 401
  sur les deux ;
- rôle local donné à ldapdan sur une instance : vu par l'autre (F-SECURITE-006) ;
- cache des annuaires vidé sur une instance : l'autre authentifie toujours ldapuser (F-SECURITE-038) ;
- capacité « Default role » coupée sur une instance : l'autre retire le royaume default-role et ldapdan perd le privilège du
  rôle par défaut en 5 s ; remise sur l'autre, la première le lui rend en 5 s (F-SECURITE-048, D-009).
État de la démonstration remis à la fin.
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P, LDAPMDP = sys.argv[1], sys.argv[2]
ok = ko = 0


def basic(u, p):
    return 'Basic ' + base64.b64encode(f'{u}:{p}'.encode()).decode()


ADMIN = basic('admin', P)
LDAPUSER, LDAPDAN = basic('ldapuser', LDAPMDP), basic('ldapdan', LDAPMDP)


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


def privilege_recherche(i):
    """Vrai si ldapdan (sans rôle de correspondance) a le privilège donné par le rôle par défaut, sur l'instance i."""
    c, s = api(i, 'GET', '/session', auth=LDAPDAN)
    return c == 200 and PRIV in s.get('privileges', [])


ROYAUMES = ['local-authenticating', 'ldap', 'user-token', 'npm-token', 'default-role']
c, l = api(1, 'GET', '/security/ldap/servers')
DEMO = [s['id'] for s in l.get('items', []) if s['name'] == 'Demo directory'][0]
_, srv = api(1, 'GET', f'/security/ldap/servers/{DEMO}')
CX, UG = dict(srv['connection'], authPassword=None), srv['userAndGroup']
_, caps = api(1, 'GET', '/capabilities')
CAP = api(1, 'GET', '/capabilities/' + [k for k in caps.get('items', []) if k.get('typeId') == 'defaultrole'][0]['id'])[1]
PRIV = None
cree = None
try:
    # Authentification par l'annuaire sur les deux instances.
    for i in (1, 2):
        c, s = api(i, 'GET', '/session', auth=LDAPUSER)
        verif(f'ldapuser authentifié par l\'instance {i}', (c, s.get('userId')), (200, 'ldapuser'))
        verif(f'mauvais mot de passe refusé par l\'instance {i}', api(i, 'GET', '/session', auth=basic('ldapuser', 'faux-' + uuid.uuid4().hex))[0], 401)
    _, s1 = api(1, 'GET', '/session', auth=LDAPDAN)
    # Privilège que seul le rôle par défaut donne à ldapdan : présent chez ldapdan.
    candidats = sorted(set(s1.get('privileges', [])))
    verif('ldapdan a des privilèges par le rôle par défaut', len(candidats) > 0, True)
    PRIV = candidats[0] if candidats else '?'

    # Annuaire créé, renommé, ordonné, supprimé d'une instance à l'autre.
    nom = f'X002 directory {uuid.uuid4().hex[:8]}'
    c, a = api(1, 'POST', '/security/ldap/servers', {'connection': dict(CX, name=nom, authScheme='none', authUsername=None), 'userAndGroup': UG})
    verif('annuaire créé (instance 1)', c, 201)
    cree = a.get('id')
    verif('annuaire lu par l\'instance 2', api(2, 'GET', f'/security/ldap/servers/{cree}')[1].get('connection', {}).get('name'), nom)
    c, _ = api(2, 'PUT', f'/security/ldap/servers/{cree}', {'connection': dict(CX, name=nom + ' renamed', authScheme='none', authUsername=None), 'userAndGroup': UG})
    verif('annuaire renommé (instance 2)', c, 200)
    verif('nouveau nom lu par l\'instance 1', api(1, 'GET', f'/security/ldap/servers/{cree}')[1].get('connection', {}).get('name'), nom + ' renamed')
    autres = [s['id'] for s in api(1, 'GET', '/security/ldap/servers')[1]['items'] if s['id'] != cree]
    verif('mis en tête (instance 1)', api(1, 'PUT', '/security/ldap/server-order', {'ids': [cree] + autres})[0], 200)
    verif('en tête pour l\'instance 2', api(2, 'GET', '/security/ldap/servers')[1]['items'][0]['id'], cree)
    verif('ldapuser toujours authentifié par l\'instance 2 (annuaire anonyme en tête)', api(2, 'GET', '/session', auth=LDAPUSER)[0], 200)
    verif('annuaire supprimé (instance 2)', api(2, 'DELETE', f'/security/ldap/servers/{cree}')[0], 204)
    verif('annuaire inconnu de l\'instance 1', api(1, 'GET', f'/security/ldap/servers/{cree}')[0], 404)
    cree = None

    # Rôles locaux d'un utilisateur de l'annuaire.
    verif('demo-dev donné à ldapdan (instance 1)', api(1, 'PUT', '/security/users/ldap/ldapdan/roles', {'roles': ['demo-dev']})[0], 200)
    attendre('demo-dev de ldapdan vu par l\'instance 2', True, lambda: 'demo-dev' in api(2, 'GET', '/security/users/ldap/ldapdan')[1].get('roles', []))
    verif('rôles de ldapdan vidés (instance 2)', api(2, 'PUT', '/security/users/ldap/ldapdan/roles', {'roles': []})[0], 200)
    attendre('plus de demo-dev pour l\'instance 1', False, lambda: 'demo-dev' in api(1, 'GET', '/security/users/ldap/ldapdan')[1].get('roles', []))

    # Cache vidé pour la grappe.
    verif('cache vidé (instance 1)', api(1, 'DELETE', '/security/ldap/cache')[0], 204)
    verif('ldapuser authentifié par l\'instance 2 après le vidage', api(2, 'GET', '/session', auth=LDAPUSER)[0], 200)

    # Rôle par défaut : capacité coupée sur l'une, vue par l'autre.
    corps = {'enabled': False, 'notes': CAP.get('notes'), 'properties': CAP['properties']}
    verif('capacité « Default role » coupée (instance 1)', api(1, 'PUT', f"/capabilities/{CAP['id']}", corps)[0], 200)
    attendre('royaume default-role retiré, vu par l\'instance 2', False, lambda: 'default-role' in api(2, 'GET', '/security/realms')[1].get('active', []))
    attendre(f'ldapdan perd {PRIV} sur l\'instance 2', False, lambda: privilege_recherche(2))
    corps['enabled'] = True
    verif('capacité « Default role » remise (instance 2)', api(2, 'PUT', f"/capabilities/{CAP['id']}", corps)[0], 200)
    attendre(f'ldapdan retrouve {PRIV} sur l\'instance 1', True, lambda: privilege_recherche(1))
finally:
    if cree:
        api(1, 'DELETE', f'/security/ldap/servers/{cree}')
    api(1, 'PUT', '/security/users/ldap/ldapdan/roles', {'roles': []})
    api(1, 'PUT', f"/capabilities/{CAP['id']}", {'enabled': True, 'notes': CAP.get('notes'), 'properties': CAP['properties']})
    api(1, 'PUT', '/security/realms', {'active': ROYAUMES})
    ids = [s['id'] for s in api(1, 'GET', '/security/ldap/servers')[1].get('items', [])]
    if DEMO in ids:
        api(1, 'PUT', '/security/ldap/server-order', {'ids': [DEMO] + [i for i in ids if i != DEMO]})

print(f'{ok} OK, {ko} échec(s)')
sys.exit(1 if ko else 0)
