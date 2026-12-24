"""Q-TRAITEMENTS-007 (comme D-028), F-TRAITEMENTS-021, RG-TRAITEMENTS-050, RG-TRAITEMENTS-051, cas T63 : la file des tâches
de mise à niveau, qu'aucune opération de l'API ne remplit (comme dans l'origine), est prouvée par ce scénario d'essai. Joué
depuis l'hôte, par le répartiteur, contre la pile d'essai :
python3 file-mise-a-niveau.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

1. Un stockage fichier d'essai, vide, est créé par l'API ; ses mesures sont faussées en base (1 000 fichiers, 1 000 000
   octets) : l'API les montre.
2. La grappe est gelée par l'API (la file attend alors le dégel : aucune tâche n'est créée pendant le gel, RG-TRAITEMENTS-047),
   puis UNE entrée est déposée directement en base dans la file (table tache_mise_a_niveau) : « blobstore.metrics.reconcile »
   (Repair - recount storage usage) pour ce stockage, datée de deux jours (plus que hangar.upgrade.queue.stale-age, 1 jour).
3. Contrôle d'état « Pending upgrade tasks », lu par l'API de l'état de chaque instance (/health/{id}) : malsain, « Upgrade
   tasks still pending: blobstore.metrics.reconcile. … », sur les deux instances (au plus le cache du contrôle, 5 min, plus
   15 s de publication).
4. Gel levé : la file prend l'entrée (scrutation toutes les 5 s, une à la fois pour la grappe) ; la tâche est lancée une fois
   (un seul journal de tâche nouveau, lu par l'API des journaux : « kind=blobstore.metrics.reconcile », « Task finished ») ;
   son résultat se lit par l'API du stockage : mesures recomptées (0 fichier, 0 octet) ; l'entrée quitte la file.
5. Contrôle d'état sain sur les deux instances : « No upgrade task pending for more than 1 day. » (après le cache).
Le gel est levé quoi qu'il arrive ; l'entrée d'essai éventuellement restée et le stockage d'essai sont retirés à la fin.
"""
import base64, json, os, subprocess, sys, time, urllib.parse, urllib.request, urllib.error, uuid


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

BASE, P, PROJET = sys.argv[1].rstrip('/'), sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
TYPE = 'blobstore.metrics.reconcile'
CONTROLE = 'Pending upgrade tasks'
PREFIXE = 'essai-file-maj-'
CACHE_MAX = 5 * 60 + 15 + 60  # cache du contrôle (5 min), publication (15 s), marge
ok = ko = 0
basic = {'Authorization': 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode(), 'Accept': 'application/json'}


def env(cle, defaut):
    chemin = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '.env')
    try:
        for ligne in open(chemin, encoding='utf-8'):
            if ligne.startswith(cle + '='):
                return ligne.split('=', 1)[1].strip() or defaut
    except OSError:
        pass
    return defaut


BASE_SQL = ['docker', 'exec', '-i', f'{PROJET}-postgres-1', 'psql', '-v', 'ON_ERROR_STOP=1', '-U',
            env('HANGAR_DB_USER', 'hangar'), '-d', env('HANGAR_DB_NAME', 'hangar'), '-tAF', '|', '-c']


def sql(q):
    return subprocess.run(BASE_SQL + [q], capture_output=True, text=True, check=True).stdout.strip()


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def req(m, path, body=None, texte=False):
    h = dict(basic)
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    if texte:
        h['Accept'] = 'text/plain'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception:
        return 0, {}
    txt = resp.read().decode(errors='replace')
    if texte:
        return code, txt
    try:
        return code, json.loads(txt) if txt else {}
    except ValueError:
        return code, {}


def instances():
    return {i['name']: i['id'] for i in req('GET', '/api/v1/instances')[1].get('items', [])}


def controle(id_instance):
    """Le contrôle « Pending upgrade tasks » d'une instance, lu par l'API de l'état : (sain, message) ou None."""
    code, corps = req('GET', f'/api/v1/health/{urllib.parse.quote(id_instance)}')
    if code != 200:
        return None
    for c in corps.get('checks', []):
        if c.get('name') == CONTROLE:
            return c.get('healthy'), c.get('message') or c.get('error') or ''
    return None


def attendre_controle(ids, sain, delai):
    """Attend que le contrôle de chaque instance soit dans l'état voulu ; rend le dernier relevé."""
    fin = time.time() + delai
    releve = {}
    while True:
        releve = {n: controle(i) for n, i in ids.items()}
        if all(r is not None and r[0] is sain for r in releve.values()):
            return True, releve
        if time.time() >= fin:
            return False, releve
        time.sleep(10)


def mesures(nom):
    """Mesures du stockage, lues par la liste des stockages (le détail ne les porte pas)."""
    code, s = req('GET', f'/api/v1/storages?q={nom}&size=100')
    for i in s.get('items', []) if code == 200 else []:
        if i.get('name') == nom:
            return i.get('fileCount'), i.get('usedBytes')
    return None


def journaux(ids):
    """Journaux de tâches « blobstore.metrics.reconcile » de chaque instance (API des journaux) : {(instance, nom)}."""
    vus = set()
    for n, i in ids.items():
        code, corps = req('GET', f'/api/v1/logs/instances/{urllib.parse.quote(i)}/files?q={TYPE}&size=100&sort=modified,desc')
        if code == 200:
            vus |= {(n, f['name']) for f in corps.get('items', []) if f.get('name', '').startswith('tasks/')}
    return vus


def file_essai():
    return sql(f"select id, statut from tache_mise_a_niveau where configuration ->> 'blobstoreName' like '{PREFIXE}%' order by id")


ids = instances()
verifie(len(ids) == 2, f'deux instances dans la grappe ({sorted(ids)})')
# Reste d'une passe interrompue : l'entrée d'essai est retirée d'abord (le contrôle d'état en tiendrait compte).
if file_essai():
    sql(f"delete from tache_mise_a_niveau where configuration ->> 'blobstoreName' like '{PREFIXE}%'")
    print('     entrée d\'essai d\'une passe précédente retirée de la file', flush=True)
autres = sql('select count(*) from tache_mise_a_niveau')
verifie(autres == '0', f'file de mise à niveau vide au départ ({autres} entrée(s))')

nom = PREFIXE + uuid.uuid4().hex[:8]
verifie(req('POST', '/api/v1/storages', {'kind': 'file', 'name': nom, 'usageAlert': None, 'file': {'path': nom}})[0] == 201,
        f'stockage d\'essai {nom} créé (vide)')
entree = None
try:
    sql(f"insert into stockage_mesure (stockage, nombre, taille) values ('{nom}', 1000, 1000000) "
        f"on conflict (stockage) do update set nombre = 1000, taille = 1000000, modifie_le = now()")
    lu = None
    for _ in range(20):
        lu = mesures(nom)
        if lu == (1000, 1000000):
            break
        time.sleep(1)
    verifie(lu == (1000, 1000000), f'mesures faussées en base, montrées par l\'API : {lu}')
    avant = journaux(ids)

    verifie(req('POST', '/api/v1/read-only/freeze', {'reason': 'Q-TRAITEMENTS-007, file de mise à niveau'})[0] == 200,
            'gel posé (la file attend le dégel)')
    try:
        time.sleep(5.5)  # vu par toutes les instances en 5 s au plus (D-009)
        config = json.dumps({'blobstoreName': nom})
        entree = sql(f"insert into tache_mise_a_niveau (type, configuration, cree_le, modifie_le) values "
                     f"('{TYPE}', '{config}'::jsonb, now() - interval '2 days', now() - interval '2 days') returning id"
                     ).splitlines()[0]
        print(f'     entrée {entree} déposée en base dans la file : {TYPE}, {nom}, datée de 2 jours', flush=True)
        print(f'     attente du contrôle « {CONTROLE} » malsain sur les deux instances (cache : 5 min)…', flush=True)
        t0 = time.time()
        malsain, releve = attendre_controle(ids, False, CACHE_MAX)
        verifie(malsain and all(f'Upgrade tasks still pending: {TYPE}.' in r[1] for r in releve.values()),
                f'RG-TRAITEMENTS-051 : contrôle malsain sur les deux instances en {time.time() - t0:.0f} s : {releve}')
        verifie(file_essai() == f'{entree}|queued', f'pendant le gel, l\'entrée attend dans la file ({file_essai()})')
    finally:
        verifie(req('POST', '/api/v1/read-only/release')[0] == 200, 'gel levé')

    print('     attente de la tâche lancée par la file…', flush=True)
    fin, reste = time.time() + 180, None
    while time.time() < fin:
        reste = sql(f'select statut from tache_mise_a_niveau where id = {entree}')
        if not reste:
            break
        time.sleep(2)
    verifie(not reste, f'RG-TRAITEMENTS-050 : tâche réussie, entrée retirée de la file (reste : {reste or "rien"})')
    lu = None
    for _ in range(30):
        lu = mesures(nom)
        if lu == (0, 0):
            break
        time.sleep(1)
    verifie(lu == (0, 0), f'résultat de la tâche, lu par l\'API du stockage : mesures recomptées {lu} (attendu (0, 0))')
    nouveaux = sorted(journaux(ids) - avant)
    textes = []
    for n, f in nouveaux:
        code, t = req('GET', f'/api/v1/logs/instances/{urllib.parse.quote(ids[n])}/files/content?name={urllib.parse.quote(f)}',
                      texte=True)
        textes.append((n, f, t if code == 200 else ''))
    lancees = [x for x in textes if f'kind={TYPE}' in x[2] and nom in x[2]]
    verifie(len(lancees) == 1, f'tâche lancée une seule fois pour la grappe : {[(n, f) for n, f, _ in lancees]} '
                               f'(journaux nouveaux : {nouveaux})')
    verifie(len(lancees) == 1 and 'Task finished' in lancees[0][2],
            'journal de la tâche (API des journaux) : « Task finished »')
    verifie(sql(f"select count(*) from tache where proprietes ->> '.upgradeEntry' = '{entree}'") == '0',
            'tâche système de la file retirée après sa réussite (exécution unique)')

    print(f'     attente du contrôle « {CONTROLE} » sain sur les deux instances (cache : 5 min)…', flush=True)
    t0 = time.time()
    sain, releve = attendre_controle(ids, True, CACHE_MAX)
    verifie(sain and all(r[1] == 'No upgrade task pending for more than 1 day.' for r in releve.values()),
            f'RG-TRAITEMENTS-051 : contrôle sain sur les deux instances en {time.time() - t0:.0f} s : {releve}')
finally:
    if entree is not None:
        sql(f'delete from tache_mise_a_niveau where id = {entree}')
    for _ in range(20):
        if req('DELETE', f'/api/v1/storages/{nom}')[0] in (204, 404):
            break
        time.sleep(1)
print(f'file-mise-a-niveau : {ok} OK, {ko} KO')
sys.exit(1 if ko else 0)
