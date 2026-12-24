"""X-002, D-006, rattrapage F (TRAITEMENTS, F-TRAITEMENTS-018, RG-TRAITEMENTS-046, RG-TRAITEMENTS-047, Q-TRAITEMENTS-006,
cas T62) : état des tâches pendant le gel de la grappe. Joué depuis l'hôte, par le répartiteur (sans affinité : les lectures
passent tour à tour par les deux instances).
python3 traitements-gel.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Une tâche qui dure (déplacement d'un dépôt de 1 000 fichiers, type qui demande la reprise) est lancée ; la grappe est gelée
pendant qu'elle tourne. Pendant le gel : la fin de l'exécution s'enregistre (état « scheduled », résultat et date du passage
lancé avant le gel), lue de même depuis les deux instances ; jamais « interrupted », même au-delà du délai de battement
(30 s). Au dégel : ni « interrupted » ni relancée (son dernier passage ne change pas). Aucune instance n'est arrêtée.
Le résultat attendu est « stopped » (arrêt demandé par le gel) ; « failed » est accepté et signalé : le déplacement ne peut
pas retirer son inscription stockage_deplacement pendant le gel (défaut de STOCKAGE, vérification TRAITEMENTS du
rattrapage F). L'état transitoire « stopping » dure le temps d'un fichier : il n'est pas exigé ici (OrdonnanceurTest le
couvre). En fin de scénario, la tâche est relancée après le dégel : le déplacement reprend son inscription et finit.
"""
import base64, json, os, sys, time, urllib.parse, urllib.request, urllib.error, uuid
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


def lever():
    for _ in range(10):
        if req('POST', '/api/v1/read-only/release')[0] == 200:
            return True
        time.sleep(1)
    return False


req('GET', '/api/v1/session')
assert req('POST', '/api/v1/session', {'username': COMPTE, 'password': P})[0] == 200
nom = 'x002-gel-' + uuid.uuid4().hex[:8]
tid = None
try:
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

    verifie(req('POST', f'/api/v1/tasks/{tid}/run')[0] == 200, 'lancée')
    etat = None
    for _ in range(80):
        etat = req('GET', f'/api/v1/tasks/{tid}')[1].get('state')
        if etat == 'running':
            break
        time.sleep(0.1)
    verifie(etat == 'running', f'en cours avant le gel ({etat})')
    time.sleep(1)

    code, js, _ = req('POST', '/api/v1/read-only/freeze', {'reason': 'T62 état des tâches pendant le gel'})
    verifie(code == 200 and js.get('frozen') is True, f'grappe gelée ({code})')
    gele = time.time()
    etats, resultats, fin = [], set(), None
    while time.time() - gele < 90:
        code, t, _ = req('GET', f'/api/v1/tasks/{tid}')
        if code == 200:
            etats.append(t.get('state'))
            resultats.add((t.get('lastRun') or {}).get('outcome'))
            if t.get('state') == 'scheduled' and (t.get('lastRun') or {}).get('outcome'):
                fin = t
                break
        time.sleep(0.2)
    vus = [e for i, e in enumerate(etats) if i == 0 or etats[i - 1] != e]
    print(f'     états lus pendant le gel : {vus}', flush=True)
    verifie(fin is not None and fin['lastRun']['outcome'] in ('stopped', 'failed'),
            f'fin de l\'exécution enregistrée pendant le gel, {round(time.time() - gele)} s après ({fin and fin["lastRun"]})')
    resultat = fin['lastRun']['outcome'] if fin else None
    if resultat == 'failed':
        print('     NOTE « failed » et non « stopped » : défaut de STOCKAGE (inscription du déplacement refusée par le gel)', flush=True)
    verifie(fin is not None and fin['lastRun'].get('startedAt') is not None, 'date du dernier passage enregistrée')
    verifie('interrupted' not in resultats, f'jamais « interrupted » pendant le gel (résultats vus : {sorted(x for x in resultats if x)})')
    lus = [req('GET', f'/api/v1/tasks/{tid}')[1] for _ in range(4)]
    verifie(all((x.get('lastRun') or {}).get('outcome') == resultat and x.get('state') == 'scheduled' for x in lus),
            'même état lu 4 fois de suite (les deux instances) pendant le gel')
    # Le gel est vu par toutes les instances en 5 s au plus (D-009) : lu après ce délai.
    time.sleep(max(0.0, gele + 5.5 - time.time()))
    verifie(all(req('GET', '/api/v1/status/writable')[0] == 503 for _ in range(2)), 'toujours gelée (écriture refusée, deux lectures)')
    # Au-delà du délai de battement (30 s) : rien ne la marque « interrupted » pendant le gel.
    time.sleep(35)
    t = req('GET', f'/api/v1/tasks/{tid}')[1]
    verifie((t.get('lastRun') or {}).get('outcome') == resultat, f'même résultat 35 s plus tard, gel tenu ({t.get("lastRun")})')

    verifie(lever(), 'gel levé')
    time.sleep(12)
    resultats, etats = set(), set()
    for _ in range(20):
        t = req('GET', f'/api/v1/tasks/{tid}')[1]
        resultats.add((t.get('lastRun') or {}).get('outcome')); etats.add(t.get('state'))
        time.sleep(0.25)
    verifie(resultats == {resultat} and etats == {'scheduled'},
            f'après le dégel : ni « interrupted » ni relancée (résultats {sorted(x for x in resultats if x)}, états {sorted(etats)})')
    verifie(fin is not None and t.get('lastRun', {}).get('startedAt') == fin['lastRun'].get('startedAt'),
            'dernier passage inchangé au dégel (aucune relance)')
    # Relancée après le dégel : le déplacement reprend son inscription et va au bout (rien ne reste bloqué).
    verifie(req('POST', f'/api/v1/tasks/{tid}/run')[0] == 200, 'relancée après le dégel')
    t = {}
    for _ in range(600):
        t = req('GET', f'/api/v1/tasks/{tid}')[1]
        if t.get('state') == 'scheduled' and (t.get('lastRun') or {}).get('startedAt') != fin['lastRun'].get('startedAt'):
            break
        time.sleep(0.2)
    verifie((t.get('lastRun') or {}).get('outcome') == 'succeeded', f'déplacement fini après le dégel ({t.get("lastRun")})')
finally:
    if req('GET', '/api/v1/status/writable')[0] == 503:
        lever()
    if tid:
        req('DELETE', f'/api/v1/tasks/{tid}')
    req('DELETE', f'/api/v1/repositories/{nom}')
    for _ in range(20):
        if req('DELETE', f'/api/v1/storages/{nom}')[0] == 204:
            break
        time.sleep(0.5)
    for t in req('GET', f'/api/v1/tasks?q={urllib.parse.quote(f"(raw, {nom})")}')[1].get('items', []):
        req('DELETE', f'/api/v1/tasks/{t["id"]}')
print(f'traitements-gel : {ok} OK, {ko} KO')
sys.exit(1 if ko else 0)
