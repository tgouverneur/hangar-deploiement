"""X-002, rattrapage F (STOCKAGE, F-STOCKAGE-023, F-STOCKAGE-070 ; RG-STOCKAGE-095, RG-STOCKAGE-096, RG-STOCKAGE-097 réécrite,
RG-FORMATS-109 ; cas S57, branche « fichier sans fiche »). python3 reparation-rf.py <base> <mot de passe admin> <projet>.

Un fichier raw est envoyé dans un dépôt raw d'essai (stockage `default`), ce que le journal de réconciliation de l'instance
qui le reçoit note (F-STOCKAGE-023) ; sa fiche est ensuite effacée directement dans PostgreSQL, hors de Hangar (ce que ni
Hurl ni l'API ne savent faire : d'où ce scénario). « Prepare repair plan », bornée au dépôt et aux 30 dernières minutes,
relit les journaux de toutes les instances et trouve l'écart `file-without-record` sans rien changer (le fichier reste
introuvable) ; « Apply repair plans » recrée la fiche (`recreated`) : le fichier se relit avec son contenu, et la fiche
recréée a son composant raw (restauration du format, RG-FORMATS-109), visible dans l'arbre du dépôt.
Les deux tâches sont uniques : celles de la démonstration sont remplacées le temps du scénario, puis recréées à
l'identique (demo-raw, 30 dernières minutes). Le dépôt d'essai est supprimé à la fin.
"""
import base64, json, os, subprocess, sys, time, urllib.request, urllib.error, uuid


# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument (même règle que securite-rf.py).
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
basic = {'Authorization': 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode(), 'Accept': 'application/json'}
TAG = uuid.uuid4().hex[:8]


def env(cle, defaut):
    chemin = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '.env')
    try:
        for ligne in open(chemin, encoding='utf-8'):
            if ligne.startswith(cle + '='):
                return ligne.split('=', 1)[1].strip() or defaut
    except OSError:
        pass
    return defaut


BASE_SQL = ['docker', 'exec', f'{PROJET}-postgres-1', 'psql', '-U', env('HANGAR_DB_USER', 'hangar'), '-d',
            env('HANGAR_DB_NAME', 'hangar'), '-tAF', '|', '-c']


def sql(q):
    return subprocess.run(BASE_SQL + [q], capture_output=True, text=True, check=True).stdout.strip()


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def req(m, path, body=None, brut=None):
    h = dict(basic)
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    if brut is not None:
        data = brut; h['Content-Type'] = 'text/plain'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=60); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception:
        return 0, b''
    return code, resp.read()


def js(b):
    try:
        return json.loads(b) if b else {}
    except ValueError:
        return {}


def taches(kind):
    return js(req('GET', f'/api/v1/tasks?kind={kind}')[1]).get('items', [])


def creer_tache(corps):
    c, b = req('POST', '/api/v1/tasks', corps)
    return js(b).get('id') if c == 201 else None


def lancer(ident, nom):
    c, _ = req('POST', f'/api/v1/tasks/{ident}/run')
    verifie(c == 200, f'« {nom} » lancée ({c})')
    for _ in range(120):
        time.sleep(1)
        t = js(req('GET', f'/api/v1/tasks/{ident}')[1])
        if t.get('state') == 'scheduled' and (t.get('lastRun') or {}).get('outcome'):
            return t
    return {}


PREP_DEMO = {'kind': 'repair-plan.prepare', 'name': 'Prepare repair plan', 'enabled': True, 'notifyOn': 'failure',
             'properties': {'period': 'recent', 'periodDays': '0', 'periodHours': '0', 'periodMinutes': '30',
                            'repositoryName': 'demo-raw'}, 'frequency': {'kind': 'on-demand'}}
APPL_DEMO = {'kind': 'repair-plan.apply', 'name': 'Apply repair plans', 'enabled': True, 'notifyOn': 'failure',
             'properties': {}, 'frequency': {'kind': 'on-demand'}}

depot = 'x002-rep-' + TAG
chemin = f'/retrouve/{TAG}.txt'
contenu = f'retrouve par le plan de reparation {TAG}'.encode()
c, _ = req('POST', '/api/v1/repositories', {'name': depot, 'format': 'raw', 'kind': 'hosted', 'online': True,
                                            'storage': {'name': 'default', 'checkContentType': False},
                                            'hosted': {'uploadPolicy': 'ALLOW'}, 'raw': {'contentDisposition': 'INLINE'}})
verifie(c == 201, f'dépôt raw {depot} créé ({c})')
c = 0
for _ in range(20):
    c, _ = req('PUT', f'/repository/{depot}{chemin}', brut=contenu)
    if c in (200, 201, 204):
        break
    time.sleep(0.5)
verifie(c in (200, 201, 204), f'fichier {chemin} envoyé ({c})')
anciens = [t['id'] for k in ('repair-plan.prepare', 'repair-plan.apply') for t in taches(k)]
prep = appl = None
try:
    efface = sql(f"delete from contenu_fichier where depot = '{depot}' and chemin = '{chemin}' returning id")
    verifie(bool(efface), f'fiche du fichier effacée directement en base (id {efface})')
    c, _ = req('GET', f'/repository/{depot}{chemin}')
    verifie(c == 404, f'fichier sans fiche introuvable ({c})')
    for i in anciens:
        req('DELETE', f'/api/v1/tasks/{i}')
    prep = creer_tache(dict(PREP_DEMO, properties=dict(PREP_DEMO['properties'], repositoryName=depot)))
    appl = creer_tache(APPL_DEMO)
    verifie(prep and appl, 'tâches de préparation et d\'application créées pour le dépôt d\'essai')
    t = lancer(prep, 'Prepare repair plan')
    verifie((t.get('lastRun') or {}).get('outcome') == 'succeeded' and (t.get('lastRun') or {}).get('planReady') is True,
            f'« Prepare repair plan » réussie, plan prêt ({t.get("lastRun")})')
    ecarts = sql(f"select genre from stockage_plan_ecart where depot = '{depot}' and chemin = '{chemin}'")
    verifie(ecarts == 'file-without-record', f'écart trouvé dans les journaux de réconciliation : « {ecarts} » (F-STOCKAGE-023)')
    c, _ = req('GET', f'/repository/{depot}{chemin}')
    verifie(c == 404, f'la préparation ne change rien : toujours introuvable ({c})')
    t = lancer(appl, 'Apply repair plans')
    verifie((t.get('lastRun') or {}).get('outcome') == 'succeeded', f'« Apply repair plans » réussie ({t.get("lastRun")})')
    resultat = sql(f"select resultat from stockage_plan_ecart where depot = '{depot}' and chemin = '{chemin}'")
    verifie(resultat == 'recreated', f'écart traité : « {resultat} »')
    c, b = req('GET', f'/repository/{depot}{chemin}')
    verifie(c == 200 and b == contenu, f'fichier relu avec son contenu ({c})')
    comp = sql(f"select coalesce(composant_id::text, '') from contenu_fichier where depot = '{depot}' and chemin = '{chemin}'")
    verifie(bool(comp), f'fiche recréée avec son composant raw (RG-FORMATS-109 ; composant {comp or "aucun"})')
    arbre = js(req('GET', f'/api/v1/browse/repositories/{depot}/tree?path=%2Fretrouve')[1]).get('items', [])
    verifie(any(i.get('name') == f'{TAG}.txt' for i in arbre), f'fichier recréé visible dans l\'arbre du dépôt ({arbre})')
finally:
    for i in (prep, appl):
        if i:
            req('DELETE', f'/api/v1/tasks/{i}')
    if not taches('repair-plan.prepare'):
        verifie(creer_tache(PREP_DEMO) is not None, 'tâche « Prepare repair plan » de la démonstration remise')
    if not taches('repair-plan.apply'):
        verifie(creer_tache(APPL_DEMO) is not None, 'tâche « Apply repair plans » de la démonstration remise')
    for _ in range(20):
        if req('DELETE', f'/api/v1/repositories/{depot}')[0] in (204, 404):
            break
        time.sleep(0.5)
print(f'reparation-rf : {ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
