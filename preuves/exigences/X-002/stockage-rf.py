"""X-002, D-028, rattrapage F (STOCKAGE, F-STOCKAGE-053, RG-STOCKAGE-112 réécrite, E-STOCKAGE-017 ; Q-STOCKAGE-009,
Q-ADMIN-006, Q-TRAITEMENTS-006 ; cas S58, S59, S60), puis le scénario du rattrapage E (stockage-re.py : S41, S56).
python3 stockage-rf.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Chaque demande « à une instance » est envoyée à cette instance-là, sans le répartiteur : `curl` lancé dans le conteneur du
répartiteur vers http://backend-1:8080 ou http://backend-2:8080 (l'instance qui répond est connue, ce que le tourniquet ne
garantit pas). Les compteurs de lignes sont lus dans PostgreSQL.

- S60 : une purge de stockage (« Storage - purge deleted files », blobstore.compact, sur un stockage File d'essai dont
  un million de fichiers supprimés sont inscrits directement en base : la tâche tourne quelques dizaines de secondes) est en cours
  quand le gel est posé ; il s'arrête ; pendant le gel, « stopped », sa date de début et l'état « scheduled » sont écrits et
  lus par les deux instances ; aucune tâche ajoutée ni retirée ; au dégel, ni « Interrupted » ni relance.
- S58 : pendant le gel, sur chaque instance, confirmation du mot de passe, ticket de téléchargement et téléchargement d'un
  support ZIP fabriqué avant le gel : 503 server.read-only, aucune ligne dans ticket_confirmation ni admin_ticket ; après le
  dégel : confirmation 201, ticket 201, téléchargement 200 avec ce ticket.
- S59 : pendant le gel, chaque instance reçoit, pour elle-même et pour l'autre, la demande des informations système, d'un
  marqueur de journal et d'un support ZIP : pour elle-même, rendu (200, 204, 202) ; pour l'autre, 503 server.read-only ;
  « Build for all instances » : 503 ; rien dans admin_demande ni admin_support_zip. Après le dégel : seuls les marqueurs
  acceptés sont dans le journal de leur instance ; l'archive fabriquée pendant le gel est prête.
Le gel est levé à la fin, quoi qu'il arrive ; le stockage, ses lignes et la tâche d'essai sont supprimés.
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
GELE = 'The server is in read-only mode; changes are refused for now.'
TAG = uuid.uuid4().hex[:8]
SUPPRIMES = int(os.environ.get('X002_SUPPRIMES', '1000000'))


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


def compter(table):
    return int(sql(f'select count(*) from {table}') or 0)


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def lire(code, txt):
    try:
        return code, json.loads(txt) if txt and txt[:1] in '{[' else (txt or {})
    except ValueError:
        return code, txt


def req(m, path, body=None):
    """Par le répartiteur."""
    h = dict(basic)
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=60); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception:
        return 0, {}
    return lire(code, resp.read().decode(errors='replace'))


def direct(instance, m, path, body=None):
    """À une instance donnée (backend-1 ou backend-2), sans le répartiteur ; identifiants passés par l'entrée standard."""
    conf = [f'url = "http://{instance}:8080{path}"', f'request = "{m}"', f'user = "{COMPTE}:{P}"', 'silent', 'show-error',
            'header = "Accept: application/json"', 'write-out = "\\n%{http_code}"', 'max-time = 60']
    if body is not None:
        conf += ['header = "Content-Type: application/json"', 'data = "@-body"']
    script = 'curl -K /dev/stdin'
    entree = '\n'.join(conf) + '\n'
    if body is not None:  # le corps ne peut pas suivre la configuration sur l'entrée standard : fichier temporaire
        nom = f'/tmp/rf-{uuid.uuid4().hex}.json'
        subprocess.run(['docker', 'exec', '-i', f'{PROJET}-repartiteur-1', 'sh', '-c', f'cat > {nom}'],
                       input=json.dumps(body), text=True, check=True)
        entree = entree.replace('@-body', '@' + nom)
        script = f'curl -K /dev/stdin; rm -f {nom}'
    r = subprocess.run(['docker', 'exec', '-i', f'{PROJET}-repartiteur-1', 'sh', '-c', script], input=entree,
                       capture_output=True, encoding='utf-8', errors='replace')
    sortie = r.stdout
    corps, _, code = sortie.rpartition('\n')
    try:
        return lire(int(code), corps)
    except ValueError:
        return 0, sortie + r.stderr


def tache(instance, ident):
    c, t = direct(instance, 'GET', f'/api/v1/tasks/{ident}')
    return t if c == 200 and isinstance(t, dict) else {}


def refus_gel(c, r):
    return c == 503 and isinstance(r, dict) and r.get('code') == 'server.read-only'


ZIP_LEGER = {'systemInformation': True, 'threadDump': False, 'configuration': False, 'security': False, 'logs': False,
             'taskLogs': False, 'auditLogs': False, 'metrics': False, 'jmx': False, 'archivedLogsDays': 0}


def derniere_archive(id_instance):
    c, r = req('GET', '/api/v1/support-zips')
    for carte in (r.get('items', []) if isinstance(r, dict) else []):
        if carte.get('instance', {}).get('id') == id_instance:
            return carte.get('latest') or {}
    return {}


# --- Préparation -------------------------------------------------------------------------------------------------------
c, r = req('GET', '/api/v1/instances')
ids = {i['name']: i['id'] for i in (r.get('items', []) if isinstance(r, dict) else []) if i.get('state') == 'running'}
NOEUDS = ('backend-1', 'backend-2')
if not verifie(all(n in ids for n in NOEUDS), f'deux instances « running » ({ids})'):
    sys.exit(1)

# Support ZIP fabriqué avant le gel (S58), sur backend-1.
c, r = direct('backend-1', 'POST', '/api/v1/support-zips', dict(ZIP_LEGER, instanceId=ids['backend-1']))
zip_avant = (r.get('items') or [{}])[0].get('name') if c == 202 and isinstance(r, dict) else None
verifie(zip_avant is not None, f'support ZIP de backend-1 commencé avant le gel ({c} {zip_avant})')
pret = False
for _ in range(120):
    a = derniere_archive(ids['backend-1'])
    if a.get('name') == zip_avant and a.get('status') in ('ready', 'failed'):
        pret = a.get('status') == 'ready'; break
    time.sleep(1)
verifie(pret, f'support ZIP {zip_avant} prêt avant le gel')

# Stockage File d'essai rempli de fichiers sans fiche, posés sur le volume partagé (S60).
nom = 'x002-rf-' + TAG
c, r = req('POST', '/api/v1/storages', {'kind': 'file', 'name': nom, 'usageAlert': None, 'file': {'path': nom}})
verifie(c == 201, f'stockage File {nom} créé ({c})')
for _ in range(20):
    if req('GET', f'/api/v1/storages/{nom}')[1].get('status') == 'running':
        break
    time.sleep(0.5)
# Fichiers supprimés à purger, inscrits directement en base (leurs fichiers n'existent pas : chaque effacement est vide).
sql(f"insert into stockage_blob_supprime (stockage, blob_id, raison, supprime_le) select '{nom}', 's60-' || g, 'x002', "
    f"now() - interval '2 days' from generate_series(1, {SUPPRIMES}) g")
print(f'     {SUPPRIMES} fichiers supprimés à purger inscrits pour {nom}', flush=True)
c, r = req('POST', '/api/v1/tasks', {'kind': 'blobstore.compact', 'name': 'x002-s60-' + TAG, 'enabled': True,
                                     'notifyOn': 'failure', 'properties': {'blobstoreName': nom, 'blobsOlderThan': '0'},
                                     'frequency': {'kind': 'on-demand'}})
id_tache = r.get('id') if c == 201 and isinstance(r, dict) else None
verifie(id_tache is not None, f'tâche « Storage - purge deleted files » sur {nom} créée ({c})')

gel_pose = False
try:
    # --- S60 : tâche en cours quand le gel est posé ----------------------------------------------------------------------
    taches = compter('tache')
    confirmations, tickets = compter('ticket_confirmation'), compter('admin_ticket')
    demandes, archives = compter('admin_demande'), compter('admin_support_zip')
    c, _ = req('POST', f'/api/v1/tasks/{id_tache}/run')
    en_cours = False
    for _ in range(40):
        if tache('backend-2', id_tache).get('state') == 'running':
            en_cours = True; break
        time.sleep(0.25)
    verifie(en_cours, f'S60 : purge lancée ({c}) et vue « running » par backend-2')
    gel_pose = verifie(req('POST', '/api/v1/read-only/freeze', {'reason': 'X-002 STOCKAGE rattrapage F'})[0] == 200, 'gel posé')
    etats, fin = [], None
    for _ in range(80):
        t = tache('backend-1', id_tache)
        etat, issue = t.get('state'), (t.get('lastRun') or {}).get('outcome')
        if not etats or etats[-1] != (etat, issue):
            etats.append((etat, issue))
        if etat == 'scheduled' and issue:
            fin = t; break
        time.sleep(0.25)
    print(f'     états lus pendant le gel : {etats}', flush=True)
    time.sleep(5.5)  # gel vu par toutes les instances (D-009)
    vus = {n: tache(n, id_tache) for n in NOEUDS}
    verifie(fin is not None and all((v.get('lastRun') or {}).get('outcome') == 'stopped' and v.get('state') == 'scheduled'
                                    for v in vus.values()),
            'S60 : la tâche arrêtée par le gel a enregistré « stopped » pendant le gel, lu par les deux instances '
            f'({ {n: (v.get("state"), (v.get("lastRun") or {}).get("outcome")) for n, v in vus.items()} })')
    debut = (vus['backend-2'].get('lastRun') or {}).get('startedAt')
    verifie(bool(debut), f'S60 : date de début du dernier passage écrite pendant le gel ({debut})')

    # --- S58 : confirmation, ticket, téléchargement -------------------------------------------------------------------------
    ident = {'username': COMPTE, 'password': P}
    for n in NOEUDS:
        c, r = direct(n, 'POST', '/api/v1/ui/password-confirmations', ident)
        verifie(refus_gel(c, r) and r.get('detail') == GELE, f'S58 : {n} : confirmation du mot de passe refusée ({c} {r})')
        c, r = direct(n, 'POST', '/api/v1/download-tickets', ident)
        verifie(refus_gel(c, r), f'S58 : {n} : ticket de téléchargement refusé ({c} {r})')
        c, r = direct(n, 'GET', f'/api/v1/support-zips/{zip_avant}/file')
        verifie(refus_gel(c, r), f'S58 : {n} : téléchargement du support ZIP fabriqué avant le gel refusé ({c})')
    verifie((compter('ticket_confirmation'), compter('admin_ticket')) == (confirmations, tickets),
            'S58 : rien d\'écrit dans ticket_confirmation ni admin_ticket pendant le gel')

    # --- S59 : demandes à soi-même et à l'autre instance ----------------------------------------------------------------
    marqueurs = {}
    zips_gel = {}
    for n in NOEUDS:
        for cible in NOEUDS:
            soi = n == cible
            c, r = direct(n, 'GET', f'/api/v1/system-information/instances/{ids[cible]}')
            if soi:
                verifie(c == 200 and r.get('hangar-node', {}).get('node-id') == ids[cible],
                        f'S59 : {n} rend ses informations système ({c})')
            else:
                verifie(refus_gel(c, r), f'S59 : {n} refuse les informations système de {cible} ({c})')
            texte = f'x002-s59-{TAG}-{n}-pour-{cible}'
            c, r = direct(n, 'POST', f'/api/v1/logs/instances/{ids[cible]}/marker', {'message': texte})
            marqueurs[texte] = (cible, soi)
            verifie(c == 204 if soi else refus_gel(c, r),
                    f'S59 : marqueur demandé à {n} pour {cible} : {c} (attendu {"204" if soi else "503 server.read-only"})')
            c, r = direct(n, 'POST', '/api/v1/support-zips', dict(ZIP_LEGER, instanceId=ids[cible]))
            if soi:
                z = (r.get('items') or [{}])[0].get('name') if c == 202 and isinstance(r, dict) else None
                zips_gel[cible] = z
                verifie(z is not None, f'S59 : {n} fabrique son support ZIP pendant le gel ({c} {z})')
            else:
                verifie(refus_gel(c, r), f'S59 : {n} refuse le support ZIP de {cible} ({c})')
        c, r = direct(n, 'POST', '/api/v1/support-zips', dict(ZIP_LEGER, instanceId=None))
        verifie(refus_gel(c, r), f'S59 : {n} refuse « Build for all instances » ({c})')
    verifie((compter('admin_demande'), compter('admin_support_zip')) == (demandes, archives),
            'S59 : rien d\'écrit dans admin_demande ni admin_support_zip pendant le gel')
    verifie(compter('tache') == taches, 'S60 : aucune tâche ajoutée ni retirée pendant le gel')
    verifie(all(direct(n, 'GET', '/api/v1/status/writable')[0] == 503 for n in NOEUDS), 'toujours gelé à la fin des essais')
finally:
    if gel_pose:
        verifie(req('POST', '/api/v1/read-only/release')[0] == 200, 'gel levé')

# --- Après le dégel ----------------------------------------------------------------------------------------------------
time.sleep(6)
for n in NOEUDS:
    t = tache(n, id_tache)
    verifie((t.get('lastRun') or {}).get('outcome') == 'stopped' and (t.get('lastRun') or {}).get('startedAt') == debut
            and t.get('state') == 'scheduled',
            f'S60 : au dégel, ni « Interrupted » ni relance, lu par {n} ({t.get("state")}, {(t.get("lastRun") or {})})')
ident = {'username': COMPTE, 'password': P}
for n in NOEUDS:
    c, r = direct(n, 'POST', '/api/v1/ui/password-confirmations', ident)
    verifie(c == 201, f'S58 : après le dégel, {n} accepte la confirmation du mot de passe ({c})')
c, r = direct('backend-2', 'POST', '/api/v1/download-tickets', ident)
ticket = r.get('ticket') if c == 201 and isinstance(r, dict) else None
verifie(ticket is not None, f'S58 : après le dégel, ticket de téléchargement donné ({c})')
c, corps = direct('backend-1', 'GET', f'/api/v1/support-zips/{zip_avant}/file?ticket={ticket}')
verifie(c == 200 and str(corps).startswith('PK'), f'S58 : après le dégel, le support ZIP se télécharge avec ce ticket ({c})')
for n in NOEUDS:
    c, txt = direct(n, 'GET', f'/api/v1/logs/instances/{ids[n]}/files/content?name=hangar.log&last=102400')
    txt = txt if isinstance(txt, str) else json.dumps(txt)
    attendus = [m for m, (cible, soi) in marqueurs.items() if cible == n and soi]
    absents = [m for m, (cible, soi) in marqueurs.items() if not soi]
    verifie(c == 200 and all(m in txt for m in attendus) and not any(m in txt for m in absents),
            f'S59 : journal de {n} : marqueur accepté présent, marqueurs refusés absents ({c})')
for n, z in zips_gel.items():
    etat = None
    for _ in range(120):
        a = derniere_archive(ids[n])
        if a.get('name') == z and a.get('status') in ('ready', 'failed'):
            etat = a.get('status'); break
        time.sleep(1)
    verifie(etat == 'ready', f'S59 : archive de {n} fabriquée pendant le gel : {z} {etat}')

# --- Nettoyage ---------------------------------------------------------------------------------------------------------
if id_tache:
    for _ in range(20):
        if req('DELETE', f'/api/v1/tasks/{id_tache}')[0] in (204, 404):
            break
        time.sleep(0.5)
sql(f"delete from stockage_blob_supprime where stockage = '{nom}'")
for _ in range(20):
    if req('DELETE', f'/api/v1/storages/{nom}')[0] in (204, 404):
        break
    time.sleep(0.5)
print(f'stockage-rf : {ok} OK, {ko} KO', flush=True)

# --- Scénario du rattrapage E (S41, S56) ---------------------------------------------------------------------------------
if os.environ.get('X002_SANS_RE'):
    sys.exit(1 if ko else 0)
re = subprocess.run([sys.executable, '-I', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'stockage-re.py'),
                     BASE, P, PROJET])
sys.exit(1 if ko or re.returncode else 0)
