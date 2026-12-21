"""X-002, rattrapage E, ADMIN (webhook global « audit », F-ADMIN-027 ; refus sans droit) : les deux instances appelées
directement, sur le réseau interne de la pile. python admin-re.py <mot de passe admin>. Code 0 si tout passe.

- un webhook global « audit » créé sur une instance est suivi par l'autre en 5 s au plus (D-009) ;
- un niveau de journal posé sur l'autre instance, retiré sur la première : exactement un appel d'audit pour chacun, jamais
  doublé (chaque instance n'envoie que ses propres enregistrements, RG-ADMIN-028), avec l'identifiant de l'instance qui l'a fait ;
- le webhook coupé sur une instance : plus aucun appel, quelle que soit l'instance qui fait le changement (5 s) ;
- sans droit (un compte qui ne fait que voir les dépôts) : 403 sur les deux instances pour la création du webhook, la liste des
  capacités, un niveau de journal, le journal d'audit, le support ZIP et le gel ; sans identifiants : 401.
Le journal du récepteur (D-027) est lu sur le réseau interne : http://recepteur-webhooks:8080/_appels. Tout ce qui est créé
est supprimé à la fin, même en cas d'échec.
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
RECEPTEUR = 'http://recepteur-webhooks:8080'
P = sys.argv[1]
ok = ko = 0


def basic(u, p):
    return 'Basic ' + base64.b64encode(f'{u}:{p}'.encode()).decode()


ADMIN = basic('admin', P)


def http(url, m='GET', data=None, headers=None, auth=ADMIN):
    h = {'Accept': 'application/json'}
    if auth:
        h['Authorization'] = auth
    h.update(headers or {})
    r = urllib.request.Request(url, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=60); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    return code, resp.read()


def api(i, m, path, body=None, auth=ADMIN):
    code, txt = http(API[i] + path, m, None if body is None else json.dumps(body).encode(),
                     {'Content-Type': 'application/json'} if body is not None else None, auth)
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


def appels(chemin):
    code, txt = http(f'{RECEPTEUR}/_appels?chemin={chemin}', auth=None)
    return json.loads(txt) if code == 200 else []


def portant(chemin, marque):
    return [a for a in appels(chemin) if marque in (a.get('corps') or '')]


def attendre(lib, attendu, f, limite=10.0, stable=0.0):
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.3)
    if r == attendu and stable:
        time.sleep(stable); r = f()
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


u = uuid.uuid4().hex[:8]
chemin = f'/x002-admin-re/{u}'
url = f'{RECEPTEUR}{chemin}'
props = {'names': ['audit'], 'url': url}
code, cap = api(1, 'POST', '/capabilities', {'typeId': 'webhook.global', 'properties': props})
verif('webhook global « audit » créé (instance 1)', code, 201)
c = cap.get('id')
noeud = {}
for i in (1, 2):
    code, js = api(i, 'GET', '/instances')
    courante = next((x for x in js.get('items', []) if x.get('current')), {})
    noeud[i] = courante.get('id')
verif('identifiants des deux instances lus, différents', bool(noeud[1]) and bool(noeud[2]) and noeud[1] != noeud[2], True)
pv = role = compte = None
try:
    time.sleep(5.5)  # D-009
    logger = f'com.example.x002.admin.{u}'
    verif('niveau de journal posé (instance 2)', api(2, 'POST', '/log-levels', {'name': logger, 'level': 'DEBUG'})[0], 200)
    attendre('un seul appel d\'audit pour la pose', 1, lambda: len(portant(chemin, logger)), 10.0, 2.0)
    verif('appel envoyé par l\'instance 2 (nodeId)', [(a.get('json') or {}).get('nodeId') for a in portant(chemin, logger)],
          [noeud[2]])
    verif('niveau de journal retiré (instance 1)', api(1, 'DELETE', f'/log-levels/{logger}')[0] < 300, True)
    attendre('un seul appel de plus pour le retrait', 2, lambda: len(portant(chemin, logger)), 10.0, 2.0)
    verif('retrait envoyé par l\'instance 1 (nodeId)',
          [(a.get('json') or {}).get('nodeId') for a in portant(chemin, logger)][1:], [noeud[1]])

    verif('webhook coupé (instance 2)', api(2, 'PUT', f'/capabilities/{c}', {'enabled': False, 'properties': props})[0], 200)
    time.sleep(5.5)
    avant = len(appels(chemin))
    for i in (1, 2):
        n = f'{logger}.off{i}'
        verif(f'niveau posé après la coupure (instance {i})', api(i, 'POST', '/log-levels', {'name': n, 'level': 'INFO'})[0], 200)
        verif(f'niveau retiré après la coupure (instance {3 - i})', api(3 - i, 'DELETE', f'/log-levels/{n}')[0] < 300, True)
    time.sleep(4)
    verif('plus aucun appel après la coupure du webhook', len(appels(chemin)) - avant, 0)

    # Sans droit, sur les deux instances.
    code, js = api(1, 'POST', '/security/privileges', {'name': f'x002-adm-vue-{u}', 'description': 'X-002', 'type': 'repository-view',
                                                      'properties': {'format': '*', 'repository': '*', 'actions': ['*']}})
    verif('privilège repository-view créé', code, 201); pv = js.get('name')
    code, js = api(2, 'POST', '/security/roles', {'id': f'x002-adm-vue-{u}', 'name': f'X-002 admin {u}', 'description': 'X-002',
                                                 'source': 'local', 'privileges': [pv], 'roles': []})
    verif('rôle créé (instance 2)', code, 201); role = js.get('id')
    mdp = f'mot-de-passe-x002-{u}'
    code, js = api(1, 'POST', '/security/local-users', {'userId': f'x002-adm-{u}', 'firstName': 'X002', 'lastName': 'Admin',
                                                       'email': f'x002-adm-{u}@example.org', 'status': 'active', 'password': mdp,
                                                       'roles': [role]})
    verif('compte sans droit d\'administration créé (instance 1)', code, 201); compte = js.get('userId')
    time.sleep(5.5)
    sans = basic(compte, mdp)
    _, inst = api(1, 'GET', '/instances')
    iid = inst.get('items', [{}])[0].get('id', 'x')
    essais = [
        ('POST', '/capabilities', {'typeId': 'webhook.global', 'properties': {'names': ['audit'], 'url': url + '/refus'}}),
        ('GET', '/capabilities', None),
        ('GET', f'/capabilities/{c}', None),
        ('POST', '/log-levels', {'name': f'{logger}.refus', 'level': 'DEBUG'}),
        ('GET', f'/logs/instances/{iid}/files/content?name=audit%2Faudit.log&last=1024', None),
        ('POST', '/support-zips/now', {'archivedLogsDays': 1}),
        ('GET', '/instances', None),
    ]
    for i in (1, 2):
        for m, path, body in essais:
            code, js = api(i, m, path, body, sans)
            verif(f'instance {i} : {m} {path.split("?")[0]} sans droit → 403', (code, js.get('code')), (403, 'auth.forbidden'))
        for m, path, body in essais[:2]:
            verif(f'instance {i} : {m} {path} sans identifiants → 401', api(i, m, path, body, None)[0], 401)
    verif('aucun appel pour un niveau refusé', len(portant(chemin, f'{logger}.refus')), 0)
finally:
    if compte:
        verif('compte supprimé', api(2, 'DELETE', f'/security/users/local/{compte}')[0], 204)
    if role:
        verif('rôle supprimé', api(1, 'DELETE', f'/security/roles/{role}')[0], 204)
    if pv:
        verif('privilège supprimé', api(2, 'DELETE', f'/security/privileges/{pv}')[0], 204)
    if c:
        verif('webhook supprimé (instance 1)', api(1, 'DELETE', f'/capabilities/{c}')[0], 204)

print(f'\n{ok} OK, {ko} en défaut')
sys.exit(1 if ko else 0)
