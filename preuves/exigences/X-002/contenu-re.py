"""X-002, rattrapage E, CONTENU (webhooks de dépôt, étiquettes) : les deux instances appelées directement, sur le réseau interne.
python contenu-re.py <mot de passe admin>. Code 0 si tout passe.

- un abonnement webhook de dépôt (« component » et « asset ») créé sur une instance est suivi par l'autre en 5 s au plus
  (D-009) : six fichiers déposés tour à tour sur les deux instances donnent exactement six appels CREATED « component »
  et six « asset », un par changement, jamais doublés (RG-CONTENU-118) ; une suppression sur l'autre instance, un seul DELETED ;
- l'abonnement supprimé sur une instance : plus aucun appel, quelle que soit l'instance qui reçoit l'envoi (5 s) ;
- poser ou retirer une étiquette sans critère est refusé par les deux instances (400 contenu.tag.criteria-required, C109,
  Q-CONTENU-009).
Le journal du récepteur (D-027) est lu sur le réseau interne : http://recepteur-webhooks:8080/_appels.
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
REP = {1: 'http://backend-1:8080/repository', 2: 'http://backend-2:8080/repository'}
RECEPTEUR = 'http://recepteur-webhooks:8080'
P = sys.argv[1]
BASIC = 'Basic ' + base64.b64encode(f'admin:{P}'.encode()).decode()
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


def resume(chemin):
    return sorted((a.get('json') or {}).get('action', '?') + ':' + a['entetes'].get('X-Hangar-Webhook-ID', '?')
                  for a in appels(chemin))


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


def connu(i, nom):
    return b'No repository with this name' not in http(f'{REP[i]}/{nom}/?describe=json')[1]


u = uuid.uuid4().hex[:8]
d = f'x002-re-{u}'
chemin = f'/x002-re/{d}'
verif('dépôt créé (instance 1)', api(1, 'POST', '/repositories', {
    'name': d, 'format': 'raw', 'kind': 'hosted', 'online': True, 'storage': {'name': 'default', 'checkContentType': False},
    'hosted': {'uploadPolicy': 'ALLOW'}, 'raw': {'contentDisposition': 'INLINE'}})[0], 201)
code, cap = api(1, 'POST', '/capabilities', {'typeId': 'webhook.repository', 'properties': {
    'repository': d, 'names': ['component', 'asset'], 'url': f'{RECEPTEUR}{chemin}'}})
verif('abonnement component + asset créé (instance 1)', code, 201)
c = cap.get('id')
t0 = time.time()
while not connu(2, d) and time.time() - t0 < 5:
    time.sleep(0.2)
time.sleep(max(0.0, 5.5 - (time.time() - t0)))  # D-009 : vu par l'autre instance en 5 s au plus

for k in range(6):
    i = 1 + k % 2
    verif(f'fichier f{k}.txt déposé (instance {i})', http(f'{REP[i]}/{d}/docs/f{k}.txt', 'PUT', b'x%d' % k)[0], 201)
attendu = sorted(['CREATED:rm:repository:component'] * 6 + ['CREATED:rm:repository:asset'] * 6)
attendre('six envois sur les deux instances : 6 appels component + 6 asset, aucun doublé', attendu, lambda: resume(chemin),
         15.0, 3.0)

code, liste = api(1, 'GET', f'/components?repository={d}')
ids = [x.get('id') for x in liste.get('items', [])]
verif('six composants listés (instance 1)', len(ids), 6)
if ids:
    verif('composant supprimé (instance 2)', api(2, 'DELETE', f'/components/{ids[0]}')[0], 204)
    attendre('un seul DELETED component et un seul DELETED asset', 2,
             lambda: sum(1 for x in resume(chemin) if x.startswith('DELETED:')), 10.0, 3.0)

verif('abonnement supprimé (instance 2)', api(2, 'DELETE', f'/capabilities/{c}')[0], 204)
time.sleep(5.5)
avant = len(appels(chemin))
for i in (1, 2):
    verif(f'fichier déposé après la fin de l\'abonnement (instance {i})',
          http(f'{REP[i]}/{d}/docs/apres-{i}.txt', 'PUT', b'apres')[0], 201)
time.sleep(4)
verif("plus aucun appel après la suppression de l'abonnement", len(appels(chemin)) - avant, 0)

t = f'x002-re-tag-{u}'
verif('étiquette créée (instance 1)', api(1, 'POST', '/tags', {'name': t})[0], 201)
for i in (1, 2):
    for m in ('POST', 'DELETE'):
        code, corps = api(i, m, f'/tags/{t}/components')
        verif(f'{m} étiquette sans critère refusé (instance {i})', (code, corps.get('code')),
              (400, 'contenu.tag.criteria-required'))
api(1, 'DELETE', f'/tags/{t}')
api(1, 'DELETE', f'/repositories/{d}')
print(f'total : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
