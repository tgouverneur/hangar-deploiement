"""X-002, vague 2 (TRAITEMENTS, ADMIN, STOCKAGE) : les deux instances appelées directement, sur le réseau interne de la pile.
python vague2.py <mot de passe admin>. Code 0 si tout passe.

- configuration vue par l'autre instance en 5 s au plus (D-009) : capacité, niveau de journalisation, courriel, stockage ;
- gel de la grappe posé sur une instance : l'autre refuse les écritures en 5 s au plus, puis les accepte après la levée ;
- une tâche créée sur une instance est lue et lancée par l'autre ;
- une tâche planifiée chaque minute ne s'exécute qu'une fois par minute pour toute la grappe (D-009) : ses journaux
  d'exécution sont comptés sur les deux instances pendant trois minutes.
"""
import json, sys, time, urllib.request, urllib.error, uuid

INST = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = sys.argv[1]
ok = ko = 0


class Client:
    def __init__(self):
        self.cookies = {}

    def req(self, inst, m, path, body=None):
        h = {'Cookie': '; '.join(f'{k}={v}' for k, v in self.cookies.items()), 'Accept': 'application/json'}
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


a = Client()
verif("connexion admin (instance 1)", a.login(1, 'admin', P), 200)
u = uuid.uuid4().hex[:8]

# Capacité créée sur 1, vue sur 2 ; supprimée sur 2, absente sur 1.
for c in a.req(1, 'GET', '/capabilities')[1].get('items', []):
    if c['typeId'] == 'baseurl':
        a.req(1, 'DELETE', f"/capabilities/{c['id']}")
c, cap = a.req(1, 'POST', '/capabilities', {'typeId': 'baseurl', 'properties': {'url': f'https://x002-{u}.example.org'}})
verif("capacité créée (instance 1)", c, 201)
attendre("capacité active vue par l'instance 2", 'active', lambda: a.req(2, 'GET', f"/capabilities/{cap.get('id')}")[1].get('state'))
verif("capacité supprimée (instance 2)", a.req(2, 'DELETE', f"/capabilities/{cap.get('id')}")[0], 204)
attendre("capacité absente pour l'instance 1", 404, lambda: a.req(1, 'GET', f"/capabilities/{cap.get('id')}")[0])

# Niveau de journalisation posé sur 2, appliqué par 1.
nom = f'com.example.x002{u}'
verif("niveau DEBUG posé (instance 2)", a.req(2, 'POST', '/log-levels', {'name': nom, 'level': 'DEBUG'})[0], 200)
attendre("niveau vu par l'instance 1", 'DEBUG',
         lambda: next((i['level'] for i in a.req(1, 'GET', f'/log-levels?q={nom}')[1].get('items', []) if i['name'] == nom), None))
verif("niveau remis (instance 1)", a.req(1, 'DELETE', f'/log-levels/{nom}')[0], 204)

# Courriel : préfixe changé sur 1, vu par 2, remis.
c, mail = a.req(1, 'GET', '/email')
corps = {k: mail[k] for k in mail if k not in ('passwordSet',)}
corps['password'] = None
verif("courriel modifié (instance 1)", a.req(1, 'PUT', '/email', dict(corps, subjectPrefix=f'[X002 {u}]'))[0], 200)
attendre("courriel vu par l'instance 2", f'[X002 {u}]', lambda: a.req(2, 'GET', '/email')[1].get('subjectPrefix'))
verif("courriel remis (instance 2)", a.req(2, 'PUT', '/email', corps)[0], 200)

# Stockage créé sur 2, en marche sur 1 ; supprimé sur 1.
st = f'x002-{u}'
verif("stockage créé (instance 2)", a.req(2, 'POST', '/storages', {'kind': 'file', 'name': st, 'usageAlert': None,
                                                                    'file': {'path': st}})[0], 201)
attendre("stockage en marche pour l'instance 1", 'running', lambda: a.req(1, 'GET', f'/storages/{st}')[1].get('status'))
verif("stockage supprimé (instance 1)", a.req(1, 'DELETE', f'/storages/{st}')[0], 204)
attendre("stockage absent pour l'instance 2", 404, lambda: a.req(2, 'GET', f'/storages/{st}')[0])

# Gel posé sur 1 : l'autre refuse les écritures ; levé sur 2 : 1 les accepte.
verif("gel posé (instance 1)", a.req(1, 'POST', '/read-only/freeze', {'reason': 'x002'})[0], 200)
attendre("instance 2 en lecture seule (/status/writable)", 503, lambda: a.req(2, 'GET', '/status/writable')[0])
verif("écriture refusée par l'instance 2", a.req(2, 'POST', '/log-levels', {'name': nom, 'level': 'INFO'})[1].get('code'),
      'server.read-only')
verif("gel levé (instance 2)", a.req(2, 'POST', '/read-only/release')[0], 200)
attendre("instance 1 accepte les écritures", 200, lambda: a.req(1, 'GET', '/status/writable')[0])

# Tâche créée sur 1, lue et lancée par 2.
c, t = a.req(1, 'POST', '/tasks', {'kind': 'blobstore.metrics.reconcile', 'name': f'x002-man-{u}', 'enabled': True,
                                   'properties': {'blobstoreName': 'default'},
                                   'frequency': {'kind': 'on-demand', 'utcOffset': '+00:00'}})
verif("tâche créée (instance 1)", c, 201)
verif("tâche lue (instance 2)", a.req(2, 'GET', f"/tasks/{t.get('id')}")[0], 200)
# Le gel vient d'être levé : l'instance qui l'a levé le voit, comme les autres, à sa relecture suivante (5 s au plus).
attendre("tâche lancée (instance 2)", 200, lambda: a.req(2, 'POST', f"/tasks/{t.get('id')}/run")[0])
attendre("dernier résultat vu par l'instance 1", 'succeeded',
         lambda: ((a.req(1, 'GET', f"/tasks/{t.get('id')}")[1].get('lastRun') or {}).get('outcome')), limite=10)
a.req(1, 'DELETE', f"/tasks/{t.get('id')}")

# Tâche chaque minute : une seule exécution par minute pour la grappe. Ses journaux portent son type et l'heure de départ
# (log/<nœud>/tasks/<type>-<aaaaMMjjHHmmssSSS>.log) : on compte ceux de toutes les instances.
inst = [i['id'] for i in a.req(1, 'GET', '/logs/instances')[1].get('items', [])]
verif("deux instances dans la grappe", len(inst), 2)
TYPE = 'blobstore.delete-temp-files'


def journaux():
    vus = []
    # Toutes les pages : une pile gardée d'un rejeu à l'autre a plus de 100 journaux de ce type par instance, et les plus
    # récents (ceux de l'essai) ne sont pas sur la première page.
    for i in inst:
        page = 0
        while True:
            rep = a.req(1, 'GET', f'/logs/instances/{i}/files?size=100&page={page}&q={TYPE}')[1]
            for f in rep.get('items', []):
                if f['name'].startswith(f'tasks/{TYPE}-'):
                    vus.append((f['name'], f['name'].rsplit('-', 1)[1][:12], i))
            page += 1
            if page >= (rep.get('page') or {}).get('totalPages', 1):
                break
    return vus


def de_la_tache(nom, i, tid):
    """Le journal d'une exécution nomme sa tâche (« Task details: id=… ») : les autres tâches du même type sont écartées."""
    h = {'Cookie': '; '.join(f'{k}={v}' for k, v in a.cookies.items())}
    url = f"{INST[1]}/logs/instances/{i}/files/content?name={urllib.request.quote(nom)}&from=0"
    with urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=20) as r:
        return f'id={tid}' in r.read().decode()


avant = set(journaux())
c, t = a.req(1, 'POST', '/tasks', {'kind': TYPE, 'name': f'x002-cron-{u}', 'enabled': True,
                                   'properties': {'blobstoreName': 'default', 'daysOlderThan': '9'},
                                   'frequency': {'kind': 'cron', 'cronExpression': '0 * * * * ?', 'utcOffset': '+00:00'}})
verif("tâche chaque minute créée (instance 1)", c, 201)
time.sleep(185)
a.req(2, 'DELETE', f"/tasks/{t.get('id')}")
nouveaux = [j for j in journaux() if j not in avant and de_la_tache(j[0], j[2], t.get('id'))]
minutes = {}
for _, m, i in nouveaux:
    minutes.setdefault(m, []).append(i)
print('exécutions par minute (instances) :', {m: v for m, v in sorted(minutes.items())})
verif("au moins 3 minutes avec une exécution", len(minutes) >= 3, True)
verif("jamais deux exécutions la même minute", max((len(v) for v in minutes.values()), default=0), 1)

print(f'total : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
