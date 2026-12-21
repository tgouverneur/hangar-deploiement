"""X-002, rattrapage E (COQUILLE) : les deux instances appelées directement, sur le réseau interne de la pile.
python coquille-re.py <mot de passe admin>. Code 0 si tout passe.

- Q-COQUILLE-008, C62, RG-COQUILLE-007, RG-SOCLE-081 : accès anonyme coupé sur l'instance 1 ; en 5 s au plus, l'instance 2
  répond à un visiteur sans identifiants par 401 auth.required sur GET /ui/about, sans en-tête Server ; les deux instances
  annoncent « Server: Hangar/<version> » à un appelant connecté (session ouverte sur l'autre instance) ; accès anonyme
  rétabli sur l'instance 2 : l'instance 1 sert About au visiteur, avec Server, en 5 s au plus.
- C21, RG-COQUILLE-034 : titre de « Interface settings » changé sur l'instance 1, servi par l'instance 2 en 5 s au plus
  (/ui/state), puis remis.
L'accès anonyme est remis à son état de départ à la fin, même en cas d'échec.
"""
import json, sys, time, urllib.request, urllib.error, uuid

INST = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = sys.argv[1]
ok = ko = 0


class Client:
    def __init__(self):
        self.cookies = {}

    def req(self, inst, m, path, body=None):
        h = {'Accept': 'application/json'}
        if self.cookies:
            h['Cookie'] = '; '.join(f'{k}={v}' for k, v in self.cookies.items())
        if 'XSRF-TOKEN' in self.cookies:
            h['X-XSRF-TOKEN'] = self.cookies['XSRF-TOKEN']
        data = None
        if body is not None:
            data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
        r = urllib.request.Request(INST[inst] + path, data=data, method=m, headers=h)
        try:
            resp = urllib.request.urlopen(r, timeout=20); code = resp.status
        except urllib.error.HTTPError as e:
            resp = e; code = e.code
        for c in resp.headers.get_all('Set-Cookie') or []:
            k, v = c.split(';')[0].split('=', 1)
            self.cookies[k] = v
        serveur = resp.headers.get('Server')
        txt = resp.read().decode() or '{}'
        try:
            js = json.loads(txt)
        except ValueError:
            js = {}
        return code, js, serveur

    def login(self, inst, u, p):
        self.req(inst, 'GET', '/session')
        return self.req(inst, 'POST', '/session', {'username': u, 'password': p})[0]


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f"OK   {lib}")
    else:
        ko += 1; print(f"KO   {lib} : obtenu {obtenu!r}, attendu {attendu!r}")


def attendre(lib, attendu, f, limite=5.0):
    debut = time.time(); v = None
    while time.time() - debut <= limite + 0.5:
        v = f()
        if v == attendu:
            verif(f"{lib} (en {time.time() - debut:.1f} s)", v, attendu); return True
        time.sleep(0.2)
    verif(f"{lib} (en {limite} s au plus)", v, attendu); return False


a = Client()
verif("connexion admin (instance 1)", a.login(1, 'admin', P), 200)
code, depart, _ = a.req(1, 'GET', '/security/anonymous')
verif("réglage de l'accès anonyme lu (instance 1)", code, 200)
reglage = {'enabled': depart.get('enabled', True), 'userId': depart.get('userId', 'anonymous'),
           'realm': depart.get('realm', 'local-authenticating')}
visiteur = lambda inst: Client().req(inst, 'GET', '/ui/about')
try:
    # Accès anonyme coupé sur l'instance 1, vu par l'instance 2.
    verif("accès anonyme coupé (instance 1)", a.req(1, 'PUT', '/security/anonymous', dict(reglage, enabled=False))[0], 200)
    attendre("instance 2 : About refusé au visiteur", 401, lambda: visiteur(2)[0])
    # L'instance qui écrit relit elle aussi la configuration partagée (chaque seconde) : 5 s au plus pour elle aussi (D-009).
    attendre("instance 1 : About refusé au visiteur", 401, lambda: visiteur(1)[0])
    for i in (1, 2):
        c, js, srv = visiteur(i)
        verif(f"instance {i} : visiteur sans identifiants → 401 auth.required", (c, js.get('code')), (401, 'auth.required'))
        verif(f"instance {i} : aucun en-tête Server pour le visiteur", srv, None)
        c, js, srv = a.req(i, 'GET', '/ui/about')
        verif(f"instance {i} : connecté (session ouverte sur l'instance 1) → 200", c, 200)
        verif(f"instance {i} : en-tête Server Hangar/<version> pour le connecté",
              (srv or '').startswith('Hangar/') and js.get('version') is not None and srv == f"Hangar/{js.get('version')}", True)
    # Rétabli sur l'instance 2, vu par l'instance 1.
    verif("accès anonyme rétabli (instance 2)", a.req(2, 'PUT', '/security/anonymous', dict(reglage, enabled=True))[0], 200)
    attendre("instance 1 : About servi au visiteur", 200, lambda: visiteur(1)[0])
    c, js, srv = visiteur(1)
    verif("instance 1 : visiteur en accès anonyme → Server Hangar/<version>", (srv or '').startswith('Hangar/'), True)
finally:
    a.req(1, 'PUT', '/security/anonymous', reglage)

# C21 : titre des réglages de l'interface vu par l'autre instance.
caps = a.req(1, 'GET', '/capabilities')[1].get('items', [])
cap = next((c for c in caps if c.get('typeId') == 'ui-settings'), None)
verif("capacité ui-settings présente", cap is not None, True)
if cap:
    detail = a.req(1, 'GET', f"/capabilities/{cap['id']}")[1]
    props = detail.get('properties', {})
    corps = {'enabled': detail.get('enabled', True), 'notes': detail.get('notes'), 'properties': props}
    titre = f"Hangar X002 {uuid.uuid4().hex[:6]}"
    try:
        verif("titre changé (instance 1)", a.req(1, 'PUT', f"/capabilities/{cap['id']}",
                                                 dict(corps, properties=dict(props, title=titre)))[0], 200)
        attendre("titre servi par l'instance 2", titre,
                 lambda: Client().req(2, 'GET', '/ui/state')[1].get('values', {}).get('uiSettings', {}).get('title'))
    finally:
        verif("titre remis (instance 2)", a.req(2, 'PUT', f"/capabilities/{cap['id']}", corps)[0], 200)
    attendre("titre remis vu par l'instance 1", props.get('title', 'Hangar'),
             lambda: Client().req(1, 'GET', '/ui/state')[1].get('values', {}).get('uiSettings', {}).get('title'))

print(f"{ok} OK, {ko} KO")
sys.exit(1 if ko else 0)
