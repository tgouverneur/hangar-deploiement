"""X-002, rattrapage A, FORMATS (D-009) : les deux instances appelées directement, sur le réseau interne.
python formats-ra.py <mot de passe admin> <preuve apt : F-FORMATS-044/apt.hurl, qui porte la clé de signature d'essai>.
Code 0 si tout passe.

- docker : un envoi par morceaux commencé sur une instance (POST), poursuivi sur l'autre (PATCH), encore sur la première
  (PATCH) et fini sur l'autre (PUT ?digest) : couche complète, lue par les deux (RG-FORMATS-120) ;
- apt : deux paquets envoyés en même temps, un par instance : après la reconstruction différée, Packages les liste tous
  les deux, et les deux instances servent le même Release (RG-FORMATS-098, -099) ;
- npm : le même paquet publié en même temps sur les deux instances (écriture unique) : un seul 200, l'autre 403.
"""
import base64, hashlib, json, os, re, sys, threading, time, urllib.request, urllib.error, uuid

B = {1: 'http://backend-1:8080', 2: 'http://backend-2:8080'}
P = sys.argv[1]
CLE = json.loads(re.search(r'^(\{"name": "preuve-.*"aptSigning".*\})$', open(sys.argv[2]).read(), re.M).group(1))['aptSigning']['privateKey']
ICI = os.path.dirname(os.path.abspath(__file__))
BASIC = 'Basic ' + base64.b64encode(f'admin:{P}'.encode()).decode()
ok = ko = 0


def http(url, m='GET', data=None, headers=None):
    h = {'Authorization': BASIC}
    h.update(headers or {})
    r = urllib.request.Request(url, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    return code, resp.read(), resp.headers


def api(i, m, path, body=None):
    code, txt, _ = http(B[i] + '/api/v1' + path, m, None if body is None else json.dumps(body).encode(),
                        {'Content-Type': 'application/json', 'Accept': 'application/json'})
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


def attendre(lib, attendu, f, limite=10.0):
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.3)
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


def depot(corps):
    code, r = api(1, 'POST', '/repositories', corps)
    verif(f"dépôt {corps['format']} {corps['kind']} créé", code, 201)
    return r


commun = {'online': True, 'storage': {'name': 'default', 'checkContentType': False}}

# --- docker : envoi par morceaux partagé entre les instances ---
d = depot({'name': f'x2-docker-{uuid.uuid4().hex[:8]}', 'format': 'docker', 'kind': 'hosted', 'hosted': {'uploadPolicy': 'ALLOW'},
           'docker': {}, **commun})
port = str(d['docker']['port'])
H = {'X-Hangar-Port-Docker': port}
attendre('dépôt docker vu par l\'instance 2', 200, lambda: http(B[2] + '/v2/', headers=H)[0])
couche = os.urandom(300000)
emp = 'sha256:' + hashlib.sha256(couche).hexdigest()
code, _, h = http(B[1] + '/v2/x2/app/blobs/uploads/', 'POST', b'', H)
verif('docker : envoi commencé sur 1', code, 202)
loc = h['Location']
morceaux = [(couche[:100000], 2), (couche[100000:200000], 1), (couche[200000:], 2)]
debut = 0
for m, i in morceaux:
    code, _, h = http(B[i] + loc, 'PATCH', m, {**H, 'Content-Type': 'application/octet-stream',
                                              'Content-Range': f'{debut}-{debut + len(m) - 1}'})
    verif(f'docker : morceau {debut}-{debut + len(m) - 1} reçu par {i}', code, 202)
    loc = h['Location']; debut += len(m)
code, _, h = http(B[1] + loc + ('&' if '?' in loc else '?') + 'digest=' + emp, 'PUT', b'', H)
verif('docker : envoi fini sur 1', code, 201)
for i in (1, 2):
    code, corps, _ = http(B[i] + f'/v2/x2/app/blobs/{emp}', headers=H)
    verif(f'docker : couche complète lue par {i}', (code, hashlib.sha256(corps).hexdigest() == emp[7:]), (200, True))
api(1, 'DELETE', f"/repositories/{d['name']}")

# --- apt : deux envois simultanés, une reconstruction pour la grappe ---
a = depot({'name': f'x2-apt-{uuid.uuid4().hex[:8]}', 'format': 'apt', 'kind': 'hosted', 'hosted': {'uploadPolicy': 'ALLOW'},
           'apt': {'distribution': 'stable'}, 'aptSigning': {'privateKey': CLE, 'passphrase': None}, **commun})
R = f"/repository/{a['name']}/"
attendre('dépôt apt vu par l\'instance 2', 404, lambda: http(B[2] + R + 'pool/x.deb')[0])
res = {}


def envoyer(i, v):
    res[i] = http(B[i] + R, 'POST', open(os.path.join(ICI, f'preuve-outil_{v}_amd64.deb'), 'rb').read(),
                  {'Content-Type': 'application/vnd.debian.binary-package'})[0]


t = [threading.Thread(target=envoyer, args=(1, '1.0')), threading.Thread(target=envoyer, args=(2, '1.1'))]
[x.start() for x in t]; [x.join() for x in t]
verif('apt : deux envois simultanés', (res[1], res[2]), (201, 201))
deux = lambda i: (lambda c, b, h: (c, b.count(b'Package: preuve-outil')))(*http(B[i] + R + 'dists/stable/main/binary-amd64/Packages'))
attendre('apt : Packages de l\'instance 1 liste les deux versions', (200, 2), lambda: deux(1), 20)
attendre('apt : Packages de l\'instance 2 liste les deux versions', (200, 2), lambda: deux(2), 20)
r1 = http(B[1] + R + 'dists/stable/Release')[1]; r2 = http(B[2] + R + 'dists/stable/Release')[1]
verif('apt : même Release servi par les deux instances', r1 == r2 and len(r1) > 0, True)
api(1, 'DELETE', f"/repositories/{a['name']}")

# --- npm : écriture unique départagée ---
n = depot({'name': f'x2-npm-{uuid.uuid4().hex[:8]}', 'format': 'npm', 'kind': 'hosted', 'hosted': {'uploadPolicy': 'ALLOW_ONCE'}, **commun})
tgz = b'\x1f\x8b' + os.urandom(64)
doc = {'_id': 'x2-outil', 'name': 'x2-outil', 'dist-tags': {'latest': '1.0.0'},
       'versions': {'1.0.0': {'name': 'x2-outil', 'version': '1.0.0', 'dist': {'shasum': hashlib.sha1(tgz).hexdigest(), 'tarball': 'http://x/x2-outil-1.0.0.tgz'}}},
       '_attachments': {'x2-outil-1.0.0.tgz': {'content_type': 'application/octet-stream', 'data': base64.b64encode(tgz).decode(), 'length': len(tgz)}}}
attendre('dépôt npm vu par l\'instance 2', 404, lambda: http(B[2] + f"/repository/{n['name']}/x2-outil")[0])
res = {}


def publier(i):
    res[i] = http(B[i] + f"/repository/{n['name']}/x2-outil", 'PUT', json.dumps(doc).encode(), {'Content-Type': 'application/json'})[0]


t = [threading.Thread(target=publier, args=(i,)) for i in (1, 2)]
[x.start() for x in t]; [x.join() for x in t]
verif('npm : même version publiée en même temps sur les deux', sorted(res.values()), [200, 403])
api(1, 'DELETE', f"/repositories/{n['name']}")

print(f'{ok} OK, {ko} échec(s)')
sys.exit(1 if ko else 0)
