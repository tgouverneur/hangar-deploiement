"""X-002 : sessions, révocation, droits et configuration vus par les deux instances, appelées directement.
Lancé sur le réseau interne de la pile : python x002.py <mot de passe admin>. Code 0 si tout passe."""
import json, sys, time, urllib.request, urllib.error

INST = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = sys.argv[1]
ok = ko = 0


class Client:
    """Un navigateur : ses cookies valent pour les deux instances (même site derrière le répartiteur)."""
    def __init__(self):
        self.cookies = {}

    def req(self, inst, m, path, body=None):
        h = {'Cookie': '; '.join(f'{k}={v}' for k, v in self.cookies.items())}
        if 'XSRF-TOKEN' in self.cookies:
            h['X-XSRF-TOKEN'] = self.cookies['XSRF-TOKEN']
        data = None
        if body is not None:
            data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
        r = urllib.request.Request(INST[inst] + path, data=data, method=m, headers=h)
        try:
            resp = urllib.request.urlopen(r, timeout=10); code = resp.status
        except urllib.error.HTTPError as e:
            resp = e; code = e.code
        for c in resp.headers.get_all('Set-Cookie') or []:
            k, v = c.split(';')[0].split('=', 1)
            if 'Max-Age=0' in c or v == '':
                self.cookies.pop(k, None)
            else:
                self.cookies[k] = v
        txt = resp.read().decode() or '{}'
        try:
            js = json.loads(txt)
        except ValueError:
            js = {}
        return code, js

    def login(self, inst, u, p):
        self.cookies = {}
        self.req(inst, 'GET', '/session')
        return self.req(inst, 'POST', '/session', {'username': u, 'password': p})[0]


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


def utilisateur(admin, inst, uid, **chg):
    c, u = admin.req(inst, 'GET', f'/security/users/local/{uid}')
    corps = {k: u[k] for k in ('userId', 'firstName', 'lastName', 'email', 'status', 'roles', 'version')}
    corps.update(chg)
    return admin.req(inst, 'PUT', f'/security/local-users/{uid}', corps)[0]


admin, alice, ancien = Client(), Client(), Client()
verif("connexion admin sur l'instance 1", admin.login(1, 'admin', P), 200)
c, s = admin.req(2, 'GET', '/session')
verif("session admin reconnue par l'instance 2", (c, s.get('authenticated')), (200, True))
verif("connexion alice sur l'instance 2", alice.login(2, 'alice', 'demo-alice-2026'), 200)
verif("alice sans users:read (instance 1)", alice.req(1, 'GET', '/security/users?source=local')[0], 403)

verif("alice reçoit demo-ops (instance 1)", utilisateur(admin, 1, 'alice', roles=['demo-ops']), 200)
attendre("nouveau droit d'alice vu par l'instance 2", 200, lambda: alice.req(2, 'GET', '/security/users?source=local')[0])
verif("alice revient à demo-dev (instance 2)", utilisateur(admin, 2, 'alice', roles=['demo-dev']), 200)
attendre("droit retiré vu par l'instance 1", 403, lambda: alice.req(1, 'GET', '/security/users?source=local')[0])

anon = {'userId': 'anonymous', 'realm': 'local-authenticating'}
verif("accès invité coupé (instance 1)", admin.req(1, 'PUT', '/security/anonymous', dict(anon, enabled=False))[0], 200)
attendre("invité coupé vu par l'instance 2 (état)", None,
         lambda: Client().req(2, 'GET', '/ui/state')[1].get('values', {}).get('anonymousUserId'))
verif("accès invité rétabli (instance 2)", admin.req(2, 'PUT', '/security/anonymous', dict(anon, enabled=True))[0], 200)
attendre("invité rétabli vu par l'instance 1 (état)", 'anonymous',
         lambda: Client().req(1, 'GET', '/ui/state')[1].get('values', {}).get('anonymousUserId'))

admin.req(1, 'DELETE', '/security/privileges/x002-essai')
verif("privilège créé (instance 2)", admin.req(2, 'POST', '/security/privileges', {
    'name': 'x002-essai', 'description': 'essai', 'type': 'wildcard', 'properties': {'pattern': 'x002:read'}})[0], 201)
verif("privilège lu (instance 1)", admin.req(1, 'GET', '/security/privileges/x002-essai')[0], 200)
verif("privilège supprimé (instance 1)", admin.req(1, 'DELETE', '/security/privileges/x002-essai')[0], 204)
verif("privilège absent (instance 2)", admin.req(2, 'GET', '/security/privileges/x002-essai')[0], 404)

verif("alice désactivée (instance 1)", utilisateur(admin, 1, 'alice', status='disabled'), 200)
attendre("session d'alice refusée par l'instance 2", 401, lambda: alice.req(2, 'GET', '/security/account')[0])
verif("connexion d'alice refusée (instance 1)", Client().login(1, 'alice', 'demo-alice-2026'), 401)
verif("alice réactivée (instance 2)", utilisateur(admin, 2, 'alice', status='active'), 200)
verif("connexion d'alice (instance 1)", alice.login(1, 'alice', 'demo-alice-2026'), 200)

ancien.cookies = dict(admin.cookies)
verif("déconnexion admin (instance 1)", admin.req(1, 'DELETE', '/session')[0], 204)
verif("ancien cookie admin : session fermée pour l'instance 2", ancien.req(2, 'GET', '/session')[1].get('authenticated'), False)
verif("ancien cookie admin : lecture protégée refusée (instance 2)", ancien.req(2, 'GET', '/security/users?source=local')[0], 401)

verif("connexion admin (instance 2)", admin.login(2, 'admin', P), 200)
verif("connexion alice (instance 1)", alice.login(1, 'alice', 'demo-alice-2026'), 200)
verif("secret de session réinitialisé (instance 2)", admin.req(2, 'POST', '/security/session-secret/reset')[0], 204)
attendre("session d'alice fermée sur l'instance 1", False, lambda: alice.req(1, 'GET', '/session')[1].get('authenticated'))

print(f'total : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
