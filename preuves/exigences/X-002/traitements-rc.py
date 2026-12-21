"""X-002, rattrapage C (TRAITEMENTS) : les deux instances appelées directement, sur le réseau interne de la pile.
python traitements-rc.py <mot de passe admin>. Code 0 si tout passe.

- T35 (RG-TRAITEMENTS-032, RG-TRAITEMENTS-040) : une tâche qui dure (déplacement d'un dépôt de 1 000 fichiers) est lancée ;
  l'instance qui l'exécute est lue dans son journal (hangar.log, « Moving repository … ») ; l'arrêt est demandé à l'AUTRE
  instance : 200, puis la tâche finit « stopped » sur l'instance qui l'exécutait, lu des deux côtés ;
- un lancement par l'autre instance est refusé pendant l'exécution (409 already-running), puis accepté après l'arrêt ;
- tout ce qui est créé est retiré (tâche, dépôt, stockage, tâche système « Remove unreferenced stored files » du stockage).
"""
import base64, json, sys, time, urllib.request, urllib.error, uuid
from concurrent.futures import ThreadPoolExecutor

INST = {1: 'http://backend-1:8080', 2: 'http://backend-2:8080'}
P = sys.argv[1]
ok = ko = 0


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte)
    else:
        ko += 1; print('KO  ', texte)


class Client:
    def __init__(self):
        self.cookies = {}

    def req(self, inst, m, path, body=None, brut=None, entetes=None):
        h = {'Cookie': '; '.join(f'{k}={v}' for k, v in self.cookies.items()), 'Accept': 'application/json'}
        h.update(entetes or {})
        if 'XSRF-TOKEN' in self.cookies:
            h['X-XSRF-TOKEN'] = self.cookies['XSRF-TOKEN']
        data = brut
        if body is not None:
            data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
        r = urllib.request.Request(INST[inst] + path, data=data, method=m, headers=h)
        try:
            resp = urllib.request.urlopen(r, timeout=30); code = resp.status
        except urllib.error.HTTPError as e:
            resp = e; code = e.code
        for c in resp.headers.get_all('Set-Cookie') or []:
            k, v = c.split(';')[0].split('=', 1)
            self.cookies[k] = v
        txt = resp.read().decode(errors='replace')
        try:
            js = json.loads(txt) if txt else {}
        except ValueError:
            js = {}
        return code, js, txt


c = Client()
c.req(1, 'GET', '/api/v1/session')
assert c.req(1, 'POST', '/api/v1/session', {'username': 'admin', 'password': P})[0] == 200
nom = 'x002-rc-' + uuid.uuid4().hex[:8]
basic = {'Authorization': 'Basic ' + base64.b64encode(f'admin:{P}'.encode()).decode()}
verifie(c.req(1, 'POST', '/api/v1/storages', {'kind': 'file', 'name': nom, 'usageAlert': None, 'file': {'path': nom}})[0] == 201,
        f'stockage {nom} créé')
verifie(c.req(1, 'POST', '/api/v1/repositories', {'name': nom, 'format': 'raw', 'kind': 'hosted', 'online': True,
        'storage': {'name': 'default', 'checkContentType': False}, 'hosted': {'uploadPolicy': 'ALLOW'},
        'raw': {'contentDisposition': 'INLINE'}})[0] == 201, f'dépôt {nom} créé')


def envoi(i):
    return Client().req(1 + i % 2, 'PUT', f'/repository/{nom}/lot/{i // 100}/f-{i}.txt', brut=f'fichier {i}'.encode(),
                        entetes=basic)[0]


time.sleep(5)
with ThreadPoolExecutor(16) as ex:
    codes = set(ex.map(envoi, range(1000)))
verifie(codes == {201}, f'1 000 fichiers envoyés, répartis sur les deux instances ({codes})')
code, t, _ = c.req(1, 'POST', '/api/v1/tasks', {'kind': 'repository.move', 'name': nom, 'enabled': True,
                   'properties': {'moveRepositoryName': nom, 'moveTargetBlobstore': nom},
                   'frequency': {'kind': 'on-demand', 'utcOffset': '+00:00'}})
verifie(code == 201, 'tâche de déplacement créée')
tid = t['id']
instances = {i['name']: i['id'] for i in c.req(1, 'GET', '/api/v1/instances')[1]['items']}


def executante():
    """Le nom de l'instance dont hangar.log dit « Moving repository <nom> »."""
    for n, iid in instances.items():
        txt = c.req(1, 'GET', f'/api/v1/logs/instances/{iid}/files/content?name=hangar.log&last=102400')[2]
        if f'Moving repository {nom} ' in txt:
            return n
    return None


verifie(c.req(1, 'POST', f'/api/v1/tasks/{tid}/run')[0] == 200, 'lancée par backend-1')
qui = None
for _ in range(40):
    etat = c.req(2, 'GET', f'/api/v1/tasks/{tid}')[1].get('state')
    qui = executante()
    if etat == 'running' and qui:
        break
    time.sleep(0.25)
verifie(etat == 'running' and qui in ('backend-1', 'backend-2'), f'en cours sur {qui}, vu par backend-2')
autre = 2 if qui == 'backend-1' else 1
code, _, _ = c.req(autre, 'POST', f'/api/v1/tasks/{tid}/run')
verifie(code == 409, f'lancement par l\'autre instance (backend-{autre}) pendant l\'exécution : 409 ({code})')
code, js, _ = c.req(autre, 'POST', f'/api/v1/tasks/{tid}/stop')
verifie(code == 200, f'arrêt demandé à l\'autre instance (backend-{autre}) : 200 ({code} {js.get("state")})')
fin = None
for _ in range(60):
    t1 = c.req(1, 'GET', f'/api/v1/tasks/{tid}')[1]
    t2 = c.req(2, 'GET', f'/api/v1/tasks/{tid}')[1]
    if (t1.get('lastRun') or {}).get('outcome') == 'stopped' and t1.get('state') == 'scheduled':
        fin = (t1, t2); break
    time.sleep(0.5)
verifie(fin is not None and (fin[1].get('lastRun') or {}).get('outcome') == 'stopped',
        f'arrêtée sur {qui}, « stopped » lu sur les deux instances')
verifie(fin is not None and fin[0]['lastRun']['durationMs'] < 14000, 'arrêtée avant la fin du déplacement')
verifie(c.req(autre, 'POST', f'/api/v1/tasks/{tid}/run')[0] == 200, 'relancée par l\'autre instance après l\'arrêt')
for _ in range(120):
    t1 = c.req(autre, 'GET', f'/api/v1/tasks/{tid}')[1]
    if (t1.get('lastRun') or {}).get('outcome') == 'succeeded' and t1.get('state') == 'scheduled':
        break
    time.sleep(0.5)
verifie((t1.get('lastRun') or {}).get('outcome') == 'succeeded', 'reprise jusqu\'au bout : « succeeded »')

# Ménage.
c.req(1, 'DELETE', f'/api/v1/tasks/{tid}')
c.req(1, 'DELETE', f'/api/v1/repositories/{nom}')
for _ in range(20):
    if c.req(1, 'DELETE', f'/api/v1/storages/{nom}')[0] == 204:
        break
    time.sleep(0.5)
for t in c.req(1, 'GET', f'/api/v1/tasks?q={urllib.parse.quote(f"(raw, {nom})")}')[1].get('items', []):
    c.req(1, 'DELETE', f'/api/v1/tasks/{t["id"]}')
print(f'traitements-rc : {ok} OK, {ko} KO')
sys.exit(1 if ko else 0)
