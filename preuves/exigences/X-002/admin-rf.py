"""X-002, rattrapage F, ADMIN (gel et demandes à une instance ; Q-ADMIN-006, Q-ADMIN-007, Q-STOCKAGE-009), sur le réseau
interne de la pile, backend-1 et backend-2 appelés directement. python admin-rf.py <mot de passe admin>. Code 0 si tout passe.
Repris des essais de l'intégration ADMIN (rattrapage F), rejoué par la vérification.

Z07 (Q-ADMIN-007) : replicationLogs refusé (400 request.malformed) ; archive « tout coché » sans log/jvm.log ni log/replication/.
L07 (Q-ADMIN-006) : gel posé ; marqueur et informations système pour l'autre instance : 503 server.read-only ; pour celle
    qui répond : marqueur écrit, rapport rendu.
Z08 (Q-ADMIN-006) : gel ; archive pour l'autre instance et pour toutes : 503 ; pour celle qui répond : 202, puis carte
    « ready » vue des deux instances.
Z09 (Q-STOCKAGE-009) : gel ; téléchargement d'une archive fabriquée avant le gel : 503 sur les deux instances, ticket 503 ;
    après le dégel : téléchargée.
Le gel est levé à la fin, même en cas d'échec.
"""
import base64, io, json, sys, time, urllib.request, urllib.error, zipfile

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = sys.argv[1]
AUTH = 'Basic ' + base64.b64encode(f'admin:{P}'.encode()).decode()
ok = ko = 0
TOUT = {k: True for k in ('systemInformation', 'threadDump', 'configuration', 'security', 'logs', 'taskLogs', 'auditLogs',
                          'metrics', 'jmx', 'limitFileSizes', 'limitZipSize')}
TOUT['archivedLogsDays'] = 0


def appel(i, m, chemin, corps=None, brut=False):
    h = {'Authorization': AUTH, 'Accept': '*/*' if brut else 'application/json'}
    data = None
    if corps is not None:
        data = json.dumps(corps).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(API[i] + chemin, data=data, method=m, headers=h)
    try:
        x = urllib.request.urlopen(r, timeout=120); code = x.status
    except urllib.error.HTTPError as e:
        x = e; code = e.code
    b = x.read()
    if brut:
        return code, b
    try:
        return code, json.loads(b or b'{}')
    except ValueError:
        return code, {}


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


def refus(code, corps):
    return (code, corps.get('code') if isinstance(corps, dict) else None)


def ici(i):
    c, j = appel(i, 'GET', '/instances')
    return next(x['id'] for x in j['items'] if x.get('current'))


def carte(i, inst):
    c, j = appel(i, 'GET', '/support-zips')
    return next((x for x in j.get('items', []) if x['instance']['id'] == inst), None)


def attendre_prete(i, inst, sauf=None, limite=180):
    t0 = time.time()
    while time.time() - t0 < limite:
        c = carte(i, inst)
        z = (c or {}).get('latest') or {}
        if z.get('status') in ('ready', 'failed') and z.get('name') != sauf:
            return z
        time.sleep(2)
    return {}


def contenu(octets):
    return zipfile.ZipFile(io.BytesIO(octets)).namelist()


def z07(lib, noms):
    verif(f'{lib} : pas de log/jvm.log', any(n.endswith('log/jvm.log') for n in noms), False)
    verif(f'{lib} : pas de log/replication/', any('log/replication/' in n for n in noms), False)
    verif(f'{lib} : log/ présent', any('/log/' in n or n.startswith('log/') for n in noms), True)


id1, id2 = ici(1), ici(2)
print(f'instances : backend-1 = {id1}, backend-2 = {id2}', flush=True)
verif('deux instances distinctes', id1 != id2, True)

# Z07 hors gel
c, j = appel(1, 'POST', '/support-zips', dict(TOUT, instanceId=id1, replicationLogs=True))
verif('Z07 : replicationLogs refusé', refus(c, j), (400, 'request.malformed'))
avant = ((carte(1, id1) or {}).get('latest') or {}).get('name')
c, j = appel(1, 'POST', '/support-zips', dict(TOUT, instanceId=id1))
verif('archive de backend-1 avant le gel', c, 202)
z = attendre_prete(2, id1, sauf=avant)
verif('archive d\'avant le gel prête (vue de backend-2)', z.get('status'), 'ready')
zip_avant = z.get('name')
c, b = appel(2, 'GET', f'/support-zips/{zip_avant}/file', brut=True)
verif('Z07 : téléchargée hors gel', c, 200)
if c == 200:
    noms = contenu(b); print(f'entrées : {len(noms)}', flush=True); z07('Z07 archive tout coché', noms)

c, j = appel(1, 'POST', '/read-only/freeze', {'reason': 'X-002 admin-rf'})
verif('gel posé', c, 200)
try:
    t0 = time.time()
    while time.time() - t0 < 10:
        c, j = appel(2, 'GET', '/read-only')
        if j.get('frozen'):
            break
        time.sleep(0.5)
    verif('gel vu par backend-2', j.get('frozen'), True)
    for i, moi, autre in ((1, id1, id2), (2, id2, id1)):
        n = f'backend-{i}'
        c, j = appel(i, 'POST', f'/logs/instances/{autre}/marker', {'message': 'essai L07 autre'})
        verif(f'L07 {n} : marqueur pour l\'autre', refus(c, j), (503, 'server.read-only'))
        c, j = appel(i, 'POST', f'/logs/instances/{moi}/marker', {'message': 'essai L07'})
        verif(f'L07 {n} : marqueur pour elle-même écrit', 200 <= c < 300, True)
        c, j = appel(i, 'GET', f'/system-information/instances/{autre}')
        verif(f'L07 {n} : informations système de l\'autre', refus(c, j), (503, 'server.read-only'))
        c, j = appel(i, 'GET', f'/system-information/instances/{moi}')
        verif(f'L07 {n} : informations système d\'elle-même', c, 200)
    c, b = appel(2, 'GET', f'/logs/instances/{id2}/files/content?name=hangar.log&last=25600', brut=True)
    verif('L07 : marqueur de backend-2 dans son journal', b'essai L07' in b, True)
    verif('L07 : rien de backend-1 pour l\'autre dans le journal de backend-2', b'essai L07 autre' in b, False)

    c, j = appel(1, 'POST', '/support-zips', dict(TOUT, instanceId=id2))
    verif('Z08 backend-1 : archive pour l\'autre', refus(c, j), (503, 'server.read-only'))
    c, j = appel(1, 'POST', '/support-zips', dict(TOUT, instanceId=None))
    verif('Z08 backend-1 : archive pour toutes', refus(c, j), (503, 'server.read-only'))
    c, j = appel(2, 'POST', '/support-zips', dict(TOUT, instanceId=None))
    verif('Z08 backend-2 : archive pour toutes', refus(c, j), (503, 'server.read-only'))
    c, j = appel(1, 'POST', '/support-zips', dict(TOUT, instanceId=id1))
    verif('Z08 backend-1 : archive pour elle-même', c, 202)
    z = attendre_prete(2, id1, sauf=zip_avant)
    verif('Z08 : archive du gel prête, vue de backend-2', z.get('status'), 'ready')
    zip_gel = z.get('name')
    z1 = ((carte(1, id1) or {}).get('latest') or {})
    verif('Z08 : même carte vue de backend-1', (z1.get('status'), z1.get('name')), ('ready', zip_gel))

    for i in (1, 2):
        c, j = appel(i, 'GET', f'/support-zips/{zip_avant}/file')
        verif(f'Z09 backend-{i} : téléchargement d\'une archive d\'avant le gel', refus(c, j), (503, 'server.read-only'))
    c, j = appel(2, 'POST', '/download-tickets', {'username': 'admin', 'password': P})
    verif('Z09 : ticket', refus(c, j), (503, 'server.read-only'))
finally:
    c, j = appel(1, 'POST', '/read-only/release')
    verif('dégel', c, 200)

t0 = time.time()
while time.time() - t0 < 10:
    c, j = appel(2, 'GET', '/read-only')
    if not j.get('frozen'):
        break
    time.sleep(0.5)
# Le dégel est lu en base par GET /read-only, mais le refus des écritures suit la configuration partagée : vu par l'autre
# instance en 5 s au plus (D-009).
t0 = time.time()
while True:
    c, b = appel(2, 'GET', f'/support-zips/{zip_avant}/file', brut=True)
    if c == 200 or time.time() - t0 > 6:
        break
    time.sleep(0.5)
verif(f'Z09 : après le dégel, archive d\'avant téléchargée par backend-2 (en {time.time() - t0:.1f} s, D-009 : 5 s au plus)', c, 200)
if zip_gel:
    c, b = appel(2, 'GET', f'/support-zips/{zip_gel}/file', brut=True)
    verif('Z08 : archive du gel téléchargée par l\'autre instance après le dégel', c, 200)
    if c == 200:
        z07('Z07 archive du gel', contenu(b))
print(f'{ok} OK, {ko} en échec', flush=True)
sys.exit(1 if ko else 0)
