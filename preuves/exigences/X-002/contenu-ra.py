"""X-002, rattrapage A, CONTENU (étiquettes, D-023) : les deux instances appelées directement, sur le réseau interne.
python contenu-ra.py <mot de passe admin>. Code 0 si tout passe.

- une étiquette créée sur une instance est lue par l'autre ; posée par l'une sur un composant, l'autre la trouve par le critère
  « tag » en 2 s au plus (RG-CONTENU-066, RG-CONTENU-128) ; supprimée par l'autre, la première ne la trouve plus ;
- le même nom d'étiquette créé en même temps sur les deux instances : un seul 201, l'autre 409 (RG-CONTENU-127), 10 fois ;
- un paquet npm publié sur une instance est dans l'API du contenu et la recherche de l'autre (D-023).
"""
import base64, json, sys, threading, time, urllib.request, urllib.error, uuid

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
REP = {1: 'http://backend-1:8080/repository', 2: 'http://backend-2:8080/repository'}
P = sys.argv[1]
BASIC = 'Basic ' + base64.b64encode(f'admin:{P}'.encode()).decode()
ok = ko = 0


def http(url, m='GET', data=None, headers=None):
    h = {'Authorization': BASIC, 'Accept': 'application/json'}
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


def attendre(lib, attendu, f, limite=5.0):
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.2)
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


def raw(nom, politique='ALLOW', online=True):
    return {'name': nom, 'format': 'raw', 'kind': 'hosted', 'online': online, 'storage': {'name': 'default', 'checkContentType': False},
            'hosted': {'uploadPolicy': politique}, 'raw': {'contentDisposition': 'INLINE'}}


def connu(i, nom):
    return b'No repository with this name' not in http(f'{REP[i]}/{nom}/?describe=json')[1]



u = uuid.uuid4().hex[:8]
d = f'x002-ra-{u}'
verif('dépôt créé (instance 1)', api(1, 'POST', '/repositories', raw(d))[0], 201)
attendre("dépôt servi par l'instance 2", True, lambda: connu(2, d))
verif('fichier déposé (instance 2)', http(f'{REP[2]}/{d}/docs/a.txt', 'PUT', b'grappe')[0], 201)
t = f'x002-tag-{u}'
verif('étiquette créée (instance 1)', api(1, 'POST', '/tags', {'name': t})[0], 201)
verif("étiquette lue par l'instance 2", api(2, 'GET', f'/tags/{t}')[0], 200)
verif('étiquette posée (instance 2)', api(2, 'POST', f'/tags/{t}/components?repository={d}')[1].get('changed'), 1)
attendre("composant trouvé par « tag » sur l'instance 1", 1, lambda: len(api(1, 'GET', f'/search/components?tag={t}')[1].get('items', [])), 2.0)
verif('étiquette supprimée (instance 2)', api(2, 'DELETE', f'/tags/{t}')[0], 204)
attendre("étiquette inconnue de l'instance 1", 404, lambda: api(1, 'GET', f'/tags/{t}')[0], 2.0)
attendre("plus rien par « tag » sur l'instance 1", 0, lambda: len(api(1, 'GET', f'/search/components?tag={t}')[1].get('items', [])), 2.0)

doubles = []
for n in range(10):
    res = {}
    barriere = threading.Barrier(2)
    nom = f'x002-double-{u}-{n}'

    def creer(i):
        barriere.wait()
        res[i] = api(i, 'POST', '/tags', {'name': nom})[0]
    th = [threading.Thread(target=creer, args=(i,)) for i in (1, 2)]
    [x.start() for x in th]; [x.join() for x in th]
    doubles.append(tuple(sorted(res.values())))
    api(1, 'DELETE', f'/tags/{nom}')
verif('10 créations simultanées du même nom : chaque fois un 201 et un 409', set(doubles), {(201, 409)})

dn = f'x002-ra-npm-{u}'
verif('dépôt npm créé (instance 2)', api(2, 'POST', '/repositories', {'name': dn, 'format': 'npm', 'kind': 'hosted', 'online': True,
      'storage': {'name': 'default', 'checkContentType': False}, 'hosted': {'uploadPolicy': 'ALLOW'}})[0], 201)
attendre("dépôt npm servi par l'instance 1", True, lambda: connu(1, dn))
paquet = f'x002-paquet-{u}'
doc = {'_id': paquet, 'name': paquet, 'description': 'Preuve', 'dist-tags': {'latest': '1.0.0'},
       'versions': {'1.0.0': {'name': paquet, 'version': '1.0.0', 'description': 'Preuve', 'keywords': [f'x002-{u}'],
                              'dist': {'tarball': f'http://hangar/repository/{dn}/{paquet}/-/{paquet}-1.0.0.tgz'}}},
       '_attachments': {f'{paquet}-1.0.0.tgz': {'content_type': 'application/octet-stream',
                                               'data': base64.b64encode(b'archive').decode(), 'length': 7}}}
verif('npm publish (instance 1)', http(f'{REP[1]}/{dn}/{paquet}', 'PUT', json.dumps(doc).encode(),
                                         {'Content-Type': 'application/json'})[0] in (200, 201), True)
attendre("paquet dans l'API du contenu de l'instance 2", 1, lambda: len(api(2, 'GET', f'/components?repository={dn}')[1].get('items', [])))
attendre("paquet dans la recherche de l'instance 2", 1, lambda: len(api(2, 'GET', f'/search/components?repository={dn}&npm.keywords=x002-{u}')[1].get('items', [])))

for x in (d, dn):
    api(1, 'DELETE', f'/repositories/{x}')
print(f'total : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
