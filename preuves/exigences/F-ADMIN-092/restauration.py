"""F-ADMIN-092, restauration de la configuration au démarrage (RG-ADMIN-072), suivie de la migration des secrets en clair
(F-ADMIN-012, RG-ADMIN-011 : mot de passe SMTP ; F-ADMIN-023, RG-ADMIN-020 : champ secret d'une capacité). Aucune opération
ne les déclenche : elles sont jouées au démarrage d'une instance (phase RESTORE, puis UPGRADE). D'où ce scénario, joué comme
ceux de Q-TRAITEMENTS-007 (fichier <preuves>/<F-…>/scenario), depuis l'hôte :
python3 restauration.py <base> <mot de passe admin> <projet>.

- une capacité « Global webhook » (événement audit, vers le récepteur de la pile, D-027, avec une clé de signature), un niveau
  de journal et les réglages du courriel (avec un mot de passe) sont enregistrés par l'API ;
- support ZIP, case « configuration » seule : work/db/capabilities.json, email.json et logging_overrides.json ; les secrets y
  valent « **REDACTED** », les listes restent des listes ; chaque fichier est réduit à la ligne de la preuve (réimporter les autres capacités écraserait
  leurs secrets par ce texte) ;
- la capacité, le niveau et le courriel sont retirés ; les trois fichiers sont posés dans <données>/db/ (volume partagé) ;
  backend-2 redémarre ;
- au démarrage : les trois parties sont réimportées (lues par le répartiteur), les fichiers supprimés ; les deux secrets
  restaurés, en clair (« **REDACTED** », à ressaisir), sont réenregistrés chiffrés (forme « v1: » du service des secrets, lue
  en base, jamais affichée), et le journal de backend-2 le dit ; la valeur est gardée : le webhook restauré signe un nouvel
  événement d'audit avec HMAC-SHA1(« **REDACTED** ») ;
- à la fin, quoi qu'il arrive : capacité et niveaux retirés, fichiers retirés, ligne du courriel remise telle qu'elle était
  (par la base, le mot de passe ne pouvant être relu). Code 0 si tout passe ; mot de passe jamais affiché.
"""
import base64, hashlib, hmac, io, json, subprocess, sys, time, urllib.error, urllib.parse, urllib.request, uuid, zipfile

# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument.
def compte_admin(mdp):
    """(nom, mot de passe) de l'administrateur de la pile."""
    import os, pathlib
    def lire(cle):
        v = os.environ.get(cle)
        if v:
            return v
        racine = pathlib.Path(__file__).resolve().parents[3]
        for f in (racine / '.env', racine / '.env.example'):
            if f.is_file():
                for ligne in f.read_text(encoding='utf-8').splitlines():
                    if ligne.startswith(cle + '='):
                        return ligne.split('=', 1)[1].strip()
        return None
    nom, secret = lire('HANGAR_DEMO_UTILISATEUR'), lire('HANGAR_DEMO_MOT_DE_PASSE')
    return (nom, secret) if nom and secret else ('admin', mdp)

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
ADMIN = 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()
B2 = f'{PROJET}-backend-2-1'
PG = f'{PROJET}-postgres-1'
REP = f'{PROJET}-repartiteur-1'
DB = '/var/lib/hangar/db'
EPURE = '**REDACTED**'
U = uuid.uuid4().hex[:12]
CHEMIN = f'f-admin-092-{U}'
NIVEAU = f'com.example.preuve.f-admin-092.n{U}'
NIVEAU2 = f'com.example.preuve.f-admin-092.e{U}'
UTILISATEUR_SMTP = f'preuve-092-{U}'
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


def api(m, path, body=None, brut=False):
    h = {'Authorization': ADMIN, 'Accept': 'application/zip' if brut else 'application/json'}
    if body is not None:
        h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + '/api/v1' + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=180); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    txt = resp.read()
    if brut:
        return code, txt
    try:
        return code, json.loads(txt or b'{}')
    except ValueError:
        return code, {}


def env_serveur(cle):
    for l in subprocess.run(['docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', B2],
                            stdout=subprocess.PIPE, text=True, check=True).stdout.splitlines():
        if l.startswith(cle + '='):
            return l.split('=', 1)[1]
    sys.exit(f'{cle} absent de {B2}')


DB_USER = env_serveur('HANGAR_DB_USER')
DB_NOM = env_serveur('HANGAR_DB_URL').rsplit('/', 1)[1].split('?')[0]


def sql(texte):
    """Une requête dans la base de la pile (psql du conteneur PostgreSQL) ; rend la sortie brute, jamais affichée."""
    r = subprocess.run(['docker', 'exec', '-i', PG, 'psql', '-qAt', '-v', 'ON_ERROR_STOP=1', '-U', DB_USER, '-d', DB_NOM],
                       input=texte, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    if r.returncode:
        raise RuntimeError('requête refusée par la base')
    return r.stdout.strip()


def sain(b):
    return subprocess.run(['docker', 'exec', REP, 'curl', '-sf', f'http://{b}:8080/actuator/health'],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def appels():
    r = subprocess.run(['docker', 'exec', REP, 'curl', '-sf', f'http://recepteur-webhooks:8080/_appels?chemin=/{CHEMIN}'],
                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    return json.loads(r.stdout or '[]') if r.returncode == 0 else []


def entete(a, nom):
    h = a.get('en-tetes') or a.get('entetes') or a.get('headers') or {}
    if isinstance(h, dict):
        return next((v for k, v in h.items() if k.lower() == nom.lower()), None)
    return next((v for k, v in h if k.lower() == nom.lower()), None)


courriel_avant = sql("select coalesce((select row_to_json(c)::text from admin_courriel c where cle = 1), '')")
capacite = None
fichiers = []
try:
    # 1. État de départ, par l'API.
    secret = f'cle-de-preuve-{uuid.uuid4().hex}'
    c, cap = api('POST', '/capabilities', {'typeId': 'webhook.global', 'notes': f'Proof F-ADMIN-092 {U}',
                                           'properties': {'names': ['audit'], 'url': f'http://recepteur-webhooks:8080/{CHEMIN}',
                                                          'secret': secret}})
    verif('capacité « Global webhook » avec clé de signature créée', c, 201)
    capacite = cap.get('id')
    c, _ = api('PUT', '/email', {'enabled': False, 'host': 'mailpit', 'port': 1025, 'username': UTILISATEUR_SMTP,
                                 'password': f'mot-de-passe-{uuid.uuid4().hex}', 'fromAddress': 'preuve-092@example.org'})
    verif('réglages du courriel avec mot de passe enregistrés', c < 300, True)
    verif('niveau de journal posé', api('POST', '/log-levels', {'name': NIVEAU, 'level': 'DEBUG'})[0] < 300, True)

    # 2. Export (support ZIP, configuration seule), réduit aux lignes de la preuve.
    rien = dict(systemInformation=False, threadDump=False, configuration=True, security=False, logs=False, taskLogs=False,
                auditLogs=False, metrics=False, jmx=False)
    c, zip_octets = api('POST', '/support-zips/now', rien, brut=True)
    verif('support ZIP, configuration seule', c, 200)
    exporte = {}
    with zipfile.ZipFile(io.BytesIO(zip_octets)) as z:
        for partie in ('capabilities', 'email', 'logging_overrides'):
            nom = next((n for n in z.namelist() if n.endswith(f'/work/db/{partie}.json')), None)
            exporte[partie] = json.loads(z.read(nom)) if nom else None
    verif('work/db : capabilities.json, email.json, logging_overrides.json', all(v is not None for v in exporte.values()), True)
    lignes = lambda v: v if isinstance(v, list) else [v] if isinstance(v, dict) and v else []
    cap_ligne = next((l for l in lignes(exporte['capabilities']) if l.get('id') == capacite), None)
    props = (cap_ligne or {}).get('proprietes')
    props = json.loads(props) if isinstance(props, str) else props or {}
    verif('capacité exportée, clé de signature épurée', props.get('secret'), EPURE)
    verif('capacité exportée, liste des événements gardée (une liste, pas un texte)', props.get('names'), ['audit'])
    courriel = next(iter(lignes(exporte['email'])), {})
    verif('courriel exporté, mot de passe épuré', (courriel.get('utilisateur'), courriel.get('mot_de_passe')), (UTILISATEUR_SMTP, EPURE))
    niveau = [l for l in lignes(exporte['logging_overrides']) if l.get('nom') == NIVEAU]
    verif('niveau exporté', [l.get('niveau') for l in niveau], ['DEBUG'])

    # 3. Retrait, puis fichiers posés dans <données>/db/ et redémarrage de backend-2.
    verif('capacité retirée', api('DELETE', f'/capabilities/{capacite}')[0], 204)
    verif('niveau retiré', api('DELETE', '/log-levels/' + urllib.parse.quote(NIVEAU, safe=''))[0] < 300, True)
    verif('réglages du courriel effacés', api('DELETE', '/email')[0] < 300, True)
    c, e = api('GET', '/email')
    verif('courriel effacé : ni utilisateur ni mot de passe', (e.get('username') in (None, ''), e.get('passwordSet')), (True, False))
    verif('capacité absente', api('GET', f'/capabilities/{capacite}')[0], 404)
    for partie, contenu in (('capabilities', [cap_ligne]), ('email', courriel), ('logging_overrides', niveau)):
        f = f'{DB}/{partie}.json'
        r = subprocess.run(['docker', 'exec', '-i', B2, 'sh', '-c', f'mkdir -p {DB} && cat > {f}'],
                           input=json.dumps(contenu).encode(), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        fichiers.append(f)
        verif(f'{partie}.json posé dans <données>/db/', r.returncode, 0)
    depuis = time.strftime('%Y-%m-%dT%H:%M:%S', time.gmtime())
    subprocess.run(['docker', 'restart', B2], check=True, stdout=subprocess.DEVNULL)
    limite = time.time() + 300
    while not sain('backend-2') and time.time() < limite:
        time.sleep(3)
    verif('backend-2 redémarré', sain('backend-2'), True)

    # 4. Ce que le démarrage a fait.
    for f in fichiers:
        verif(f'{f.rsplit("/", 1)[1]} supprimé après l\'import', subprocess.run(['docker', 'exec', B2, 'test', '-e', f]).returncode != 0, True)
    for i in (1, 2):  # par le répartiteur, sans affinité : les deux instances
        c, cap = api('GET', f'/capabilities/{capacite}')
        verif(f'capacité restaurée, même identifiant et même adresse (lecture {i})',
              (c, (cap.get('properties') or {}).get('url')), (200, f'http://recepteur-webhooks:8080/{CHEMIN}'))
        c, e = api('GET', '/email')
        verif(f'courriel restauré, mot de passe présent (lecture {i})', (e.get('host'), e.get('username'), e.get('passwordSet')),
              ('mailpit', UTILISATEUR_SMTP, True))
        c, n = api('GET', '/log-levels?q=' + urllib.parse.quote(NIVEAU, safe=''))
        verif(f'niveau restauré (lecture {i})', [x.get('level') for x in n.get('items', []) if x.get('name') == NIVEAU], ['DEBUG'])
    mdp = sql('select mot_de_passe from admin_courriel where cle = 1')
    verif('F-ADMIN-012 : mot de passe SMTP restauré en clair, réenregistré chiffré (forme v1:)',
          (mdp.startswith('v1:'), mdp != EPURE), (True, True))
    cle = sql(f"select proprietes->>'secret' from capacite where id = '{capacite}'")
    verif('F-ADMIN-023 : clé de signature de la capacité restaurée en clair, réenregistrée chiffrée (forme v1:)',
          (cle.startswith('v1:'), cle != EPURE), (True, True))
    journal = subprocess.run(['docker', 'logs', '--since', depuis, B2], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    verif('journal de backend-2 : parties restaurées',
          all(f'Configuration part {p} restored' in journal for p in ('email', 'capabilities', 'logging_overrides')), True)
    verif('journal de backend-2 : « 2 secret(s) moved to the secret store »', '2 secret(s) moved to the secret store' in journal, True)
    # La valeur est gardée : la clé déchiffrée signe le webhook.
    verif('événement d\'audit (niveau posé)', api('POST', '/log-levels', {'name': NIVEAU2, 'level': 'INFO'})[0] < 300, True)
    recus = []
    limite = time.time() + 30
    while time.time() < limite:
        recus = [a for a in appels() if NIVEAU2 in (a.get('corps') or '')]
        if recus:
            break
        time.sleep(1)
    verif('webhook restauré : appel reçu', len(recus) >= 1, True)
    if recus:
        a = recus[0]
        attendu = hmac.new(EPURE.encode(), (a.get('corps') or '').encode('utf-8'), hashlib.sha1).hexdigest()
        verif('signature HMAC-SHA1 avec la clé restaurée (valeur gardée par le chiffrement)',
              entete(a, 'X-Hangar-Webhook-Signature') == attendu, True)
finally:
    for f in fichiers:
        subprocess.run(['docker', 'exec', B2, 'rm', '-f', f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if capacite:
        api('DELETE', f'/capabilities/{capacite}')
    for n in (NIVEAU, NIVEAU2):
        api('DELETE', '/log-levels/' + urllib.parse.quote(n, safe=''))
    try:
        if courriel_avant:
            sql("delete from admin_courriel where cle = 1;\n"
                f"insert into admin_courriel select * from json_populate_record(null::admin_courriel, $j${courriel_avant}$j$);")
        else:
            sql('delete from admin_courriel where cle = 1')
    except RuntimeError:
        print('ECHEC remise des réglages du courriel', flush=True); ko += 1

print(f'restauration : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
