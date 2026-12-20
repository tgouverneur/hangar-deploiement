"""X-002, vague 3 (DEPOTS, FORMATS, CONTENU) : les deux instances appelées directement, sur le réseau interne de la pile.
python vague3.py <mot de passe admin>. Code 0 si tout passe.

- un dépôt créé sur une instance est servi par l'autre en 5 s au plus (D-009) ; mis hors ligne sur l'une, l'autre refuse ;
- un fichier déposé par un client sur une instance est lu par l'autre, dans l'arbre et dans la recherche de l'autre
  (un seul contenu en base partagée) ; un fichier envoyé par l'API d'envoi sur l'une est servi sur /repository/ par l'autre ;
- écriture unique (ALLOW_ONCE) : le même chemin envoyé en même temps aux deux instances : un seul 201, l'autre 400 ;
- état d'un distant bloqué automatiquement par une instance, vu par l'autre ;
- dépôt supprimé sur une instance : l'autre ne sert plus son contenu en 5 s au plus.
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
d = f'x002-v3-{u}'
verif('dépôt créé (instance 1)', api(1, 'POST', '/repositories', raw(d))[0], 201)
attendre("dépôt servi par l'instance 2", True, lambda: connu(2, d))
verif('fichier déposé par un client (instance 2)', http(f'{REP[2]}/{d}/docs/a.txt', 'PUT', b'grappe')[0], 201)
verif("fichier lu par l'instance 1", http(f'{REP[1]}/{d}/docs/a.txt'), (200, b'grappe'))
verif("fichier dans l'arbre de l'instance 1", [x['name'] for x in api(1, 'GET', f'/browse/repositories/{d}/tree?path=docs')[1].get('items', [])], ['a.txt'])
verif("fichier dans la recherche de l'instance 2", [x['path'] for x in api(2, 'GET', f'/search/assets?repository={d}')[1].get('items', [])], ['/docs/a.txt'])

# Envoi par l'API de CONTENU sur 1, servi sur /repository/ par 2.
lim = '----x002' + u
corps = (f'--{lim}\r\nContent-Disposition: form-data; name="raw.directory"\r\n\r\nbin\r\n'
         f'--{lim}\r\nContent-Disposition: form-data; name="raw.asset1"; filename="b.txt"\r\nContent-Type: text/plain\r\n\r\nenvoi\r\n'
         f'--{lim}\r\nContent-Disposition: form-data; name="raw.asset1.filename"\r\n\r\nb.txt\r\n--{lim}--\r\n').encode()
verif("envoi par l'API d'envoi (instance 1)", http(f'{API[1]}/components?repository={d}', 'POST', corps,
                                                  {'Content-Type': f'multipart/form-data; boundary={lim}'})[0], 201)
verif("fichier envoyé servi par l'instance 2", http(f'{REP[2]}/{d}/bin/b.txt'), (200, b'envoi'))

# Écriture unique : même chemin, en même temps, sur les deux instances.
d1 = f'x002-v3-once-{u}'
verif('dépôt ALLOW_ONCE créé (instance 2)', api(2, 'POST', '/repositories', raw(d1, 'ALLOW_ONCE'))[0], 201)
attendre("dépôt ALLOW_ONCE servi par l'instance 1", True, lambda: connu(1, d1))
attendre("dépôt ALLOW_ONCE servi par l'instance 2", True, lambda: connu(2, d1))
doubles = []
for n in range(10):
    res = {}
    barriere = threading.Barrier(2)

    def envoyer(i):
        barriere.wait()
        res[i] = http(f'{REP[i]}/{d1}/f{n}.txt', 'PUT', f'instance {i}'.encode())[0]
    t = [threading.Thread(target=envoyer, args=(i,)) for i in (1, 2)]
    [x.start() for x in t]; [x.join() for x in t]
    doubles.append(tuple(sorted(res.values())))
verif('10 envois simultanés du même chemin : chaque fois un 201 et un 400', set(doubles), {(201, 400)})
gardes = {http(f'{REP[1]}/{d1}/f{n}.txt')[1] == http(f'{REP[2]}/{d1}/f{n}.txt')[1] for n in range(10)}
verif('les deux instances servent le même contenu gardé', gardes, {True})

# Hors ligne sur 2 : l'instance 1 refuse l'envoi en 5 s au plus.
verif('dépôt mis hors ligne (instance 2)', api(2, 'PUT', f'/repositories/{d}', raw(d, online=False))[0], 200)
attendre("envoi refusé par l'instance 1 (hors ligne)", True, lambda: http(f'{REP[1]}/{d}/c.txt', 'PUT', b'x')[0] != 201)

# Distant bloqué automatiquement par 1, état vu par 2.
dp = f'x002-v3-proxy-{u}'
verif('proxy vers un port fermé créé (instance 1)', api(1, 'POST', '/repositories', {
    'name': dp, 'format': 'raw', 'kind': 'proxy', 'online': True, 'storage': {'name': 'default', 'checkContentType': False},
    'raw': {'contentDisposition': 'INLINE'}, 'proxy': {'remoteUrl': 'http://127.0.0.1:1/', 'componentMaxAgeMinutes': 1440,
                                                       'metadataMaxAgeMinutes': 1440},
    'negativeCache': {'enabled': False, 'ttlMinutes': 1440}, 'httpClient': {'blocked': False, 'autoBlock': True}})[0], 201)
attendre("proxy servi par l'instance 1", True, lambda: connu(1, dp))
http(f'{REP[1]}/{dp}/a.txt')
attendre("état « auto-blocked » vu par l'instance 2", 'auto-blocked', lambda: next(
    (x['remote'] for x in api(2, 'GET', '/repository-statuses')[1].get('items', []) if x['name'] == dp), None))

# Suppression sur 1 : l'instance 2 ne sert plus le contenu.
verif('dépôt supprimé (instance 1)', api(1, 'DELETE', f'/repositories/{d}')[0], 204)
attendre("contenu plus servi par l'instance 2", 404, lambda: http(f'{REP[2]}/{d}/docs/a.txt')[0])
for x in (d1, dp):
    api(2, 'DELETE', f'/repositories/{x}')

print(f'total : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
