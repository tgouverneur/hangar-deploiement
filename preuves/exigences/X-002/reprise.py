"""X-002, D-017, rattrapage C (TRAITEMENTS, F-TRAITEMENTS-016, RG-TRAITEMENTS-043, RG-TRAITEMENTS-044, cas T37) : reprise d'une
tâche interrompue par l'arrêt brutal de son instance. Joué depuis l'hôte, par le répartiteur.
python3 reprise.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Une tâche qui demande la reprise (déplacement d'un dépôt de 1 000 fichiers) est lancée ; son instance (lue dans hangar.log,
« Moving repository … ») est tuée (`docker kill`) en pleine exécution ; l'autre instance la marque « interrupted » (plus de
signe de vie depuis 30 s) et la relance une fois (source « recovery ») ; elle finit « succeeded », tous les fichiers sont
lisibles. L'instance tuée est relancée ensuite ; la session de l'administrateur est gardée tout du long.
"""
import base64, json, os, subprocess, sys, time, urllib.parse, urllib.request, urllib.error, uuid
from concurrent.futures import ThreadPoolExecutor


# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument (même règle que stockage-rf.py, securite-rf.py).
def compte_admin(mdp):
    """(nom, mot de passe) de l'administrateur de la pile."""
    def lire(cle):
        v = os.environ.get(cle)
        if v:
            return v
        racine = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..')
        for nom in ('.env', '.env.example'):
            try:
                for ligne in open(os.path.join(racine, nom), encoding='utf-8'):
                    if ligne.startswith(cle + '='):
                        return ligne.split('=', 1)[1].strip()
            except OSError:
                pass
        return None
    nom, secret = lire('HANGAR_DEMO_UTILISATEUR'), lire('HANGAR_DEMO_MOT_DE_PASSE')
    return (nom, secret) if nom and secret else ('admin', mdp)

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
ok = ko = 0
cookies = {}
basic = {'Authorization': 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()}


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)


def req(m, path, body=None, brut=None, entetes=None, garder=True):
    h = {'Accept': 'application/json'}
    if garder:
        h['Cookie'] = '; '.join(f'{k}={v}' for k, v in cookies.items())
        if 'XSRF-TOKEN' in cookies:
            h['X-XSRF-TOKEN'] = cookies['XSRF-TOKEN']
    h.update(entetes or {})
    data = brut
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception as e:  # connexion coupée par l'arrêt brutal (D-017)
        return 0, {}, str(e)
    if garder:
        for c in resp.headers.get_all('Set-Cookie') or []:
            k, v = c.split(';')[0].split('=', 1)
            cookies[k] = v
    txt = resp.read().decode(errors='replace')
    try:
        js = json.loads(txt) if txt else {}
    except ValueError:
        js = {}
    return code, js, txt


req('GET', '/api/v1/session')
assert req('POST', '/api/v1/session', {'username': COMPTE, 'password': P})[0] == 200
nom = 'x002-reprise-' + uuid.uuid4().hex[:8]
verifie(req('POST', '/api/v1/storages', {'kind': 'file', 'name': nom, 'usageAlert': None, 'file': {'path': nom}})[0] == 201,
        f'stockage {nom} créé')
verifie(req('POST', '/api/v1/repositories', {'name': nom, 'format': 'raw', 'kind': 'hosted', 'online': True,
        'storage': {'name': 'default', 'checkContentType': False}, 'hosted': {'uploadPolicy': 'ALLOW'},
        'raw': {'contentDisposition': 'INLINE'}})[0] == 201, f'dépôt {nom} créé')
time.sleep(5)
with ThreadPoolExecutor(16) as ex:
    codes = set(ex.map(lambda i: req('PUT', f'/repository/{nom}/lot/{i // 100}/f-{i}.txt', brut=f'fichier {i}'.encode(),
                                     entetes=basic, garder=False)[0], range(1000)))
verifie(codes == {201}, f'1 000 fichiers envoyés ({codes})')
code, t, _ = req('POST', '/api/v1/tasks', {'kind': 'repository.move', 'name': nom, 'enabled': True,
                 'properties': {'moveRepositoryName': nom, 'moveTargetBlobstore': nom},
                 'frequency': {'kind': 'on-demand', 'utcOffset': '+00:00'}})
verifie(code == 201, 'tâche de déplacement créée (reprise demandée par son type)')
tid = t['id']
instances = {i['name']: i['id'] for i in req('GET', '/api/v1/instances')[1]['items']}


def executante():
    for n, iid in instances.items():
        txt = req('GET', f'/api/v1/logs/instances/{iid}/files/content?name=hangar.log&last=102400')[2]
        if f'Moving repository {nom} ' in txt:
            return n
    return None


verifie(req('POST', f'/api/v1/tasks/{tid}/run')[0] == 200, 'lancée')
qui = None
for _ in range(40):
    qui = executante()
    if qui:
        break
    time.sleep(0.25)
verifie(qui in ('backend-1', 'backend-2'), f'en cours sur {qui}')
conteneur = f'{PROJET}-{qui}-1'
time.sleep(1)
subprocess.run(['docker', 'kill', conteneur], check=True, capture_output=True)
tue = time.time()
print(f'     {conteneur} tué (docker kill)', flush=True)
vus, fin = set(), None
while time.time() - tue < 180:
    code, t, _ = req('GET', f'/api/v1/tasks/{tid}')
    if code == 200:
        vus.add((t.get('lastRun') or {}).get('outcome'))
        if (t.get('lastRun') or {}).get('outcome') == 'succeeded' and t.get('state') == 'scheduled':
            fin = t; break
    time.sleep(0.25)
interrompue = 'interrupted' in vus
verifie(interrompue, f'marquée « interrupted » par l\'autre instance (résultats vus : {sorted(x for x in vus if x)})')
verifie(fin is not None, f'relancée une fois, finie « succeeded » {round(time.time() - tue)} s après l\'arrêt brutal')
lus = [req('GET', f'/repository/{nom}/lot/{i // 100}/f-{i}.txt', entetes=basic, garder=False) for i in (0, 333, 666, 999)]
verifie(all(c == 200 and txt == f'fichier {i}' for (c, _, txt), i in zip(lus, (0, 333, 666, 999))), 'fichiers lisibles après la reprise')
verifie(req('GET', '/api/v1/session')[1].get('authenticated') is True, 'session de l\'administrateur gardée')
subprocess.run(['docker', 'start', conteneur], check=True, capture_output=True)
print(f'     {conteneur} relancé', flush=True)

req('DELETE', f'/api/v1/tasks/{tid}')
req('DELETE', f'/api/v1/repositories/{nom}')
for _ in range(20):
    if req('DELETE', f'/api/v1/storages/{nom}')[0] == 204:
        break
    time.sleep(0.5)
for t in req('GET', f'/api/v1/tasks?q={urllib.parse.quote(f"(raw, {nom})")}')[1].get('items', []):
    req('DELETE', f'/api/v1/tasks/{t["id"]}')
print(f'reprise : {ok} OK, {ko} KO')
sys.exit(1 if ko else 0)
