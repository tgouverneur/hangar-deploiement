"""X-002, D-028, rattrapage E (STOCKAGE, F-STOCKAGE-053, RG-STOCKAGE-111, RG-STOCKAGE-112, Q-STOCKAGE-008, E-STOCKAGE-015,
cas S41 et S56) : une grappe gelée reste vivante, et rien d'autre ne s'écrit en base. Joué depuis l'hôte, par le répartiteur.
python3 stockage-re.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Le gel est posé par l'API ; pendant 60 s, les compteurs d'écriture de PostgreSQL (pg_stat_user_tables : lignes insérées,
modifiées, supprimées par table) sont relevés : seules les tables de la liste fermée de RG-STOCKAGE-112 bougent ; le signal de
vie des deux instances (admin_instance) avance, des verrous de tâches (shedlock) et des mesures sont écrits. Une création de
stockage est refusée par les deux instances (S41). backend-2 est arrêté proprement (`docker stop`) : backend-1 le voit arrêté ;
il est relancé pendant le gel et rejoint la grappe (signal de vie neuf, « running »). Le gel est levé à la fin, quoi qu'il
arrive ; une création réussit ensuite et est supprimée.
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

# RG-STOCKAGE-112 : tables du fonctionnement de la grappe, inscriptibles pendant le gel (BaseGelee.PERMISES) ; tache : mise à
# jour seule (état d'exécution, verrou de la tâche).
PERMISES = {'admin_gel', 'spring_session', 'spring_session_attributes', 'shedlock', 'verrou_ressource', 'configuration',
            'admin_grappe', 'admin_instance', 'traitements_instance', 'stockage_mesure', 'usage_requetes', 'controle_sante',
            'tache_execution_noeud'}
MISE_A_JOUR_SEULE = {'tache'}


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


def compteurs():
    """Lignes écrites par table depuis le démarrage de PostgreSQL ; relevé après que les instances ont publié leurs
    statistiques (pg_stat_force_next_flush n'agit que sur sa propre session : on attend 2 s)."""
    time.sleep(2)
    r = {}
    for ligne in sql('select relname, n_tup_ins, n_tup_upd, n_tup_del from pg_stat_user_tables').splitlines():
        t, i, u, d = ligne.split('|')
        r[t] = (int(i), int(u), int(d))
    return r


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)


def req(m, path, body=None, base=None):
    h = dict(basic)
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request((base or BASE) + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=30); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception as e:
        return 0, {}
    txt = resp.read().decode(errors='replace')
    try:
        return code, json.loads(txt) if txt else {}
    except ValueError:
        return code, {}


def instances():
    return {i['name']: i for i in req('GET', '/api/v1/instances')[1].get('items', [])}


def battements():
    return dict(l.split('|') for l in sql('select nom_noeud, battement_le from admin_instance').splitlines())


nom = 'x002-gel-' + uuid.uuid4().hex[:8]
corps = {'kind': 'file', 'name': nom, 'usageAlert': None, 'file': {'path': nom}}
b2 = f'{PROJET}-backend-2-1'
verifie(req('POST', '/api/v1/read-only/freeze', {'reason': 'X-002 STOCKAGE, grappe gelée vivante'})[0] == 200, 'gel posé')
try:
    time.sleep(5.5)  # vu par toutes les instances en 5 s au plus (D-009)
    refus = [req('POST', '/api/v1/storages', corps)[0] for _ in range(4)]
    verifie(all(c in (409, 503) for c in refus) and req('GET', f'/api/v1/storages/{nom}')[0] == 404,
            f'S41 : création de stockage refusée par les deux instances pendant le gel ({refus}), rien d\'enregistré')
    avant, batt0 = compteurs(), battements()
    print('     60 s de grappe gelée…', flush=True)
    time.sleep(60)
    apres, batt1 = compteurs(), battements()
    bouge = {t for t in apres if apres[t] != avant.get(t, (0, 0, 0))}
    hors = sorted(t for t in bouge if t not in PERMISES and not (
        t in MISE_A_JOUR_SEULE and apres[t][0] == avant.get(t, (0, 0, 0))[0] and apres[t][2] == avant.get(t, (0, 0, 0))[2]))
    print(f'     tables écrites pendant le gel : {sorted(bouge)}', flush=True)
    verifie(not hors, f'S56 : aucune table hors de la liste fermée de RG-STOCKAGE-112 n\'est écrite (hors liste : {hors})')
    verifie(all(batt1.get(n, '') > batt0.get(n, '') for n in ('backend-1', 'backend-2')),
            f'S56 : signal de vie des deux instances mis à jour ({batt0} → {batt1})')
    verifie('shedlock' in bouge, 'S56 : verrous des tâches de la grappe écrits (shedlock)')
    verifie(bool(bouge & {'stockage_mesure', 'usage_requetes', 'controle_sante'}),
            f'S56 : mesures écrites ({sorted(bouge & {"stockage_mesure", "usage_requetes", "controle_sante"})})')
    verifie(all(i.get('state') == 'running' for i in instances().values()) and len(instances()) == 2,
            'S56 : les deux instances se voient « running » pendant le gel')
    subprocess.run(['docker', 'stop', b2], check=True, capture_output=True)
    print(f'     {b2} arrêté proprement (docker stop)', flush=True)
    vu = None
    for _ in range(60):
        e = instances().get('backend-2', {}).get('state')
        if e and e != 'running':
            vu = e; break
        time.sleep(1)
    verifie(vu is not None, f'S56 : backend-2 vu arrêté par backend-1 pendant le gel (« {vu} »)')
    subprocess.run(['docker', 'start', b2], check=True, capture_output=True)
    print(f'     {b2} relancé pendant le gel', flush=True)
    revenu = False
    for _ in range(180):
        i = instances().get('backend-2', {})
        if i.get('state') == 'running' and battements().get('backend-2', '') > batt1.get('backend-2', ''):
            revenu = True; break
        time.sleep(1)
    verifie(revenu, 'backend-2 relancé pendant le gel rejoint la grappe (« running », signal de vie neuf)')
    for _ in range(120):  # les deux instances servent de nouveau (le refus vient alors de l'une ou de l'autre)
        if subprocess.run(['docker', 'exec', f'{PROJET}-repartiteur-1', 'curl', '-sf', 'http://backend-2:8080/actuator/health'],
                          capture_output=True).returncode == 0:
            break
        time.sleep(1)
    refus = [req('POST', '/api/v1/storages', corps)[0] for _ in range(4)]
    verifie(all(c in (409, 503) for c in refus), f'création toujours refusée par les deux instances ({refus})')
finally:
    verifie(req('POST', '/api/v1/read-only/release')[0] == 200, 'gel levé')
time.sleep(5.5)
code = 0
for _ in range(10):
    code = req('POST', '/api/v1/storages', corps)[0]
    if code == 201:
        break
    time.sleep(1)
verifie(code == 201, f'après la levée, la création réussit ({code})')
for _ in range(20):
    if req('DELETE', f'/api/v1/storages/{nom}')[0] in (204, 404):
        break
    time.sleep(0.5)
print(f'stockage-re : {ok} OK, {ko} KO')
sys.exit(1 if ko else 0)
