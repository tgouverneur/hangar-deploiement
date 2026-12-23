"""X-002, rattrapage E, DEPOTS (webhook global « repository ») : les deux instances appelées directement, sur le réseau interne.
python depots-re.py <mot de passe admin> [compte admin, « admin » par défaut ; X-014 : sur une pile neuve,
le compte créé par le setup (HANGAR_DEMO_UTILISATEUR)]. Code 0 si tout passe.

- un webhook global « repository » créé sur une instance est suivi par l'autre en 5 s au plus (D-009) ;
- un dépôt créé sur l'autre instance, modifié sur la première, supprimé sur l'autre : exactement un appel CREATED, un
  UPDATED, un DELETED, jamais doublés (RG-DEPOTS-120), chacun avec l'identifiant de l'instance qui a fait le changement ;
- le webhook coupé sur une instance : plus aucun appel, quelle que soit l'instance qui crée ou supprime un dépôt (5 s).
Le journal du récepteur (D-027) est lu sur le réseau interne : http://recepteur-webhooks:8080/_appels.
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
RECEPTEUR = 'http://recepteur-webhooks:8080'
P = sys.argv[1]
COMPTE = sys.argv[2] if len(sys.argv) > 2 else 'admin'
BASIC = 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()
ok = ko = 0


def http(url, m='GET', data=None, headers=None, auth=True):
    h = {'Accept': 'application/json'}
    if auth:
        h['Authorization'] = BASIC
    h.update(headers or {})
    r = urllib.request.Request(url, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    return code, resp.read()


def api(i, m, path, body=None):
    code, txt = http(API[i] + path, m, None if body is None else json.dumps(body).encode(),
                     {'Content-Type': 'application/json'} if body is not None else None)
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
    code, txt = http(f'{RECEPTEUR}/_appels?chemin={chemin}', auth=False)
    return json.loads(txt) if code == 200 else []


def actions(chemin, nom):
    return [(a.get('json') or {}).get('action', '?') for a in appels(chemin)
            if ((a.get('json') or {}).get('repository') or {}).get('name') == nom]


def attendre(lib, attendu, f, limite=10.0, stable=0.0):
    """Attend f() == attendu (au plus `limite` s), puis vérifie que la valeur ne bouge plus pendant `stable` s."""
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.3)
    if r == attendu and stable:
        time.sleep(stable); r = f()
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


def depot(nom, online=True):
    return {'name': nom, 'format': 'raw', 'kind': 'hosted', 'online': online,
            'storage': {'name': 'default', 'checkContentType': False}, 'hosted': {'uploadPolicy': 'ALLOW'},
            'raw': {'contentDisposition': 'INLINE'}}


u = uuid.uuid4().hex[:8]
chemin = f'/x002-depots-re/{u}'
url = f'{RECEPTEUR}{chemin}'
code, cap = api(1, 'POST', '/capabilities', {'typeId': 'webhook.global', 'properties': {'names': ['repository'], 'url': url}})
verif('webhook global « repository » créé (instance 1)', code, 201)
c = cap.get('id')
time.sleep(5.5)  # D-009 : vu par l'autre instance en 5 s au plus

d = f'x002-dep-{u}'
verif('dépôt créé (instance 2)', api(2, 'POST', '/repositories', depot(d))[0], 201)
attendre('un seul CREATED', ['CREATED'], lambda: actions(chemin, d), 10.0, 2.0)
verif('dépôt modifié (instance 1)', api(1, 'PUT', f'/repositories/{d}', depot(d, online=False))[0], 200)
attendre('un seul UPDATED de plus', ['CREATED', 'UPDATED'], lambda: actions(chemin, d), 10.0, 2.0)
verif('dépôt supprimé (instance 2)', api(2, 'DELETE', f'/repositories/{d}')[0], 204)
attendre('un seul DELETED de plus, rien de doublé', ['CREATED', 'UPDATED', 'DELETED'], lambda: actions(chemin, d), 10.0, 3.0)
ids = [(a.get('json') or {}).get('nodeId') for a in appels(chemin)
       if ((a.get('json') or {}).get('repository') or {}).get('name') == d]
verif('trois identifiants de nœud non vides', len([x for x in ids if x]), 3)
verif('CREATED et DELETED (instance 2) et UPDATED (instance 1) : nœuds différents', len(ids) == 3 and ids[0] == ids[2] != ids[1],
      True)

verif('webhook coupé (instance 2)', api(2, 'PUT', f'/capabilities/{c}', {
    'enabled': False, 'properties': {'names': ['repository'], 'url': url}})[0], 200)
time.sleep(5.5)
avant = len(appels(chemin))
for i in (1, 2):
    n = f'x002-dep-off-{i}-{u}'
    verif(f'dépôt créé après la coupure (instance {i})', api(i, 'POST', '/repositories', depot(n))[0], 201)
    verif(f'dépôt supprimé après la coupure (instance {3 - i})', api(3 - i, 'DELETE', f'/repositories/{n}')[0], 204)
time.sleep(4)
verif('plus aucun appel après la coupure du webhook', len(appels(chemin)) - avant, 0)
verif('webhook supprimé (instance 1)', api(1, 'DELETE', f'/capabilities/{c}')[0], 204)

print(f'\n{ok} OK, {ko} en défaut')
sys.exit(1 if ko else 0)
