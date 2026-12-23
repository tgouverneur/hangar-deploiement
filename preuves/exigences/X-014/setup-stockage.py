"""X-014, D-032 : le setup initial d'une installation neuve, partie STOCKAGE (F-STOCKAGE-073, F-STOCKAGE-059 ;
RG-STOCKAGE-123, RG-STOCKAGE-124 ; cas S61 à S64 de modules/stockage/spec.md). Joué comme les scénarios de
Q-TRAITEMENTS-007 (fichier <preuves>/<F-…>/scenario).

Le setup ne se passe qu'une fois par base : la pile qui rejoue les preuves l'a déjà fini. Comme exigences/X-014/
setup-securite.py, ce scénario monte à côté d'elle, sans la toucher, une installation neuve d'essai : un serveur (image du
serveur de la pile, réseau interne de la pile, base vide hangar_x014s dans le PostgreSQL de la pile, volume de données
vide, sans fichier de clés) et un jeu d'écrans (image des écrans de la pile, /api/ relayé à ce serveur). Les réglages S3
du déploiement (MinIO de la pile) sont gardés : l'étape en est pré-remplie. Trois passes, chacune sur une base et un
volume neufs :

1. « fichier » (mode compose) : S64 (aucun stockage en base avant la fin du setup), jeton faux refusé puis juste,
   préchoix « Shared folder », « Test connection » du dossier, refus (kind absent, s3 absent), S61 (fin du setup :
   stockage File « default », chemin « default », démarré, dossier <blobs>/default créé sur le volume), plus aucun compte
   par défaut, jeton refusé après la fin ;
2. « s3 » (mode kubernetes) : préchoix « S3 » pré-rempli par le déploiement (clé secrète masquée), S63 (adresse sans
   service : test et étape refusés avec le message du test, rien rangé), S62 (compartiment hangar-essai du MinIO de la
   pile : test réussi, « ******** » garde la clé du déploiement, fin du setup : stockage S3 « default » démarré, clé secrète
   absente de GET /setup, de l'API des stockages et de la table stockage ; les dépôts par défaut s'y rangent ; un fichier
   envoyé à un dépôt raw y arrive, relu) ;
3. « ecran » : l'étape « Storage » de l'assistant à l'écran (Playwright, exigences/X-014/setup-stockage.etape.ts,
   conteneur Playwright de [rejouer-preuves]) : préchoix, « Test connection », S63 à l'écran, S3 pré-rempli, récapitulatif,
   fin ; puis, par l'API : stockage S3 « default » sur le compartiment choisi à l'écran.

python3 setup-stockage.py <base> <mot de passe admin> <projet> [fichier|s3|ecran]…, depuis l'hôte, dans le dépôt
hangar-deploiement de la pile. Mots de passe, clés et jeton passés par fichiers d'environnement temporaires (600), jamais
affichés ni dans une ligne de commande. Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import base64, http.cookiejar, json, os, pathlib, secrets, socket, subprocess, sys, tempfile, time, urllib.error, urllib.request

ICI = pathlib.Path(__file__).resolve().parent
PREUVES = ICI.parents[1]
IMG_PLAYWRIGHT = 'mcr.microsoft.com/playwright:v1.66.1-noble'
BASE_DB = 'hangar_x014s'
ALIAS = 'x014s-serveur'
MASQUE = '********'
FORMATS = ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


def valeur_env(cle, defaut=None):
    v = os.environ.get(cle)
    if v:
        return v
    for f in (PREUVES.parent / '.env', PREUVES.parent / '.env.example'):
        if f.is_file():
            for ligne in f.read_text(encoding='utf-8').splitlines():
                if ligne.startswith(cle + '='):
                    return ligne.split('=', 1)[1].strip()
    if defaut is not None:
        return defaut
    sys.exit(f'{cle} introuvable')


def sh(*args, check=False, sortie=False):
    r = subprocess.run(list(args), stdout=subprocess.PIPE if sortie else subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
    if check and r.returncode:
        raise RuntimeError(f'commande en échec : {" ".join(args[:3])}')
    return r.stdout if sortie else r.returncode


def port_libre():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        return s.getsockname()[1]


class Client:
    """Un navigateur minimal : cookies (session de setup, session de Hangar, XSRF-TOKEN), JSON ou octets."""

    def __init__(self, base):
        self.base = base
        self.pot = http.cookiejar.CookieJar()
        self.ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.pot))

    def brut(self, methode, url, donnees=None, type_=None, auth=None):
        entetes = {'Accept': 'application/json'}
        if auth:
            entetes['Authorization'] = 'Basic ' + base64.b64encode(f'{auth[0]}:{auth[1]}'.encode()).decode()
        if type_:
            entetes['Content-Type'] = type_
        xsrf = next((c.value for c in self.pot if c.name == 'XSRF-TOKEN'), None)
        if xsrf and methode != 'GET':
            entetes['X-XSRF-TOKEN'] = xsrf
        r = urllib.request.Request(url, method=methode, headers=entetes, data=donnees)
        try:
            with self.ouvreur.open(r, timeout=120) as rep:
                return rep.status, rep.read()
        except urllib.error.HTTPError as e:
            return e.code, e.read()

    def appel(self, methode, chemin, corps=None):
        code, brut = self.brut(methode, self.base + '/api/v1' + chemin,
                               None if corps is None else json.dumps(corps).encode(), None if corps is None else 'application/json')
        try:
            return code, (json.loads(brut) if brut else {})
        except ValueError:
            return code, {}


def erreurs(rep):
    return [(e.get('field'), e.get('code'), e.get('message')) for e in (rep or {}).get('errors') or []]


class Installation:
    """Un serveur neuf et ses écrans, à côté de la pile (même montage que exigences/X-014/setup-securite.py)."""

    def __init__(self, projet):
        self.projet = projet
        modele = f'{projet}-backend-1-1'
        self.image = sh('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
        self.image_ecrans = sh('docker', 'inspect', '-f', '{{.Config.Image}}', f'{projet}-frontend-1-1', sortie=True).strip()
        env = [l for l in sh('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele, sortie=True).splitlines() if l]
        retires = ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG', 'LANGUAGE', 'LC_ALL', 'JAVA_VERSION',
                   'HANGAR_DB_URL', 'HANGAR_SETUP_TOKEN', 'HANGAR_ADMIN_PASSWORD', 'HANGAR_SECURITY_RANDOM_PASSWORD',
                   'HANGAR_DEPLOYMENT_MODE')
        self.env = [l for l in env if l.split('=', 1)[0] not in retires]
        self.db_user = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
        self.s3_cle = next((l.split('=', 1)[1] for l in env if l.startswith('HANGAR_S3_ACCESS_KEY=')), '')
        self.s3_secret = next((l.split('=', 1)[1] for l in env if l.startswith('HANGAR_S3_SECRET_KEY=')), '')
        self.blobs = next((l.split('=', 1)[1] for l in env if l.startswith('HANGAR_STORAGE_DIR=')), '/var/lib/hangar/blobs')
        self.pg = f'{projet}-postgres-1'
        self.rep = f'{projet}-repartiteur-1'
        self.serveur = f'{projet}-x014s-serveur'
        self.ecrans = f'{projet}-x014s-ecrans'
        self.volume = f'{projet}_x014s'
        self.port = port_libre()
        self.base = f'http://127.0.0.1:{self.port}'
        self.jeton = secrets.token_urlsafe(32)
        self.dossier = tempfile.mkdtemp(prefix='x014s-')

    def psql(self, sql, base='postgres'):
        return sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', base, '-c', sql, sortie=True)

    def retirer(self):
        for n in (self.ecrans, self.serveur):
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', self.volume)
        self.psql(f'drop database if exists {BASE_DB} with (force)')

    def demarrer(self, mode):
        self.retirer()
        self.psql(f'create database {BASE_DB}')
        if self.psql(f"select 1 from pg_database where datname = '{BASE_DB}'").strip() != '1':
            raise RuntimeError('base d\'essai non créée')
        sh('docker', 'volume', 'create', self.volume, check=True)
        fichier = os.path.join(self.dossier, 'serveur.env')
        with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
            f.write('\n'.join(self.env + [f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_DB}', 'HANGAR_NOEUD=x014s',
                                          f'HANGAR_SETUP_TOKEN={self.jeton}', f'HANGAR_DEPLOYMENT_MODE={mode}']) + '\n')
        sh('docker', 'run', '-d', '--name', self.serveur, '--network', f'{self.projet}_interne', '--network-alias', ALIAS,
           '-v', f'{self.volume}:/var/lib/hangar', '--env-file', fichier, self.image, check=True)
        os.unlink(fichier)
        limite = time.time() + 420
        while time.time() < limite:
            if sh('docker', 'exec', self.rep, 'curl', '-sf', f'http://{ALIAS}:8080/actuator/health') == 0:
                break
            time.sleep(5)
        else:
            raise RuntimeError('serveur d\'essai pas sain en 420 s')
        conf = os.path.join(self.dossier, 'x014s.conf')
        with open(conf, 'w', encoding='utf-8') as f:
            f.write('location /api/ {\n  proxy_pass http://%s:8080;\n  proxy_http_version 1.1;\n'
                    '  proxy_set_header Host $http_host;\n  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n'
                    '  proxy_set_header X-Forwarded-Proto $scheme;\n  proxy_set_header X-Forwarded-Host $http_host;\n'
                    '  proxy_set_header Connection "";\n  proxy_pass_header Server;\n  client_max_body_size 0;\n}\n'
                    'location /repository/ {\n  proxy_pass http://%s:8080;\n  proxy_set_header Host $http_host;\n'
                    '  client_max_body_size 0;\n}\n' % (ALIAS, ALIAS))
        os.chmod(conf, 0o644)
        os.chmod(self.dossier, 0o755)
        sh('docker', 'create', '--name', self.ecrans, '--network', f'{self.projet}_interne', '-p', f'127.0.0.1:{self.port}:80',
           '-v', f'{conf}:/etc/nginx/hangar.d/x014s.conf:ro', self.image_ecrans, check=True)
        sh('docker', 'network', 'connect', f'{self.projet}_expose', self.ecrans, check=True)
        sh('docker', 'start', self.ecrans, check=True)
        limite = time.time() + 60
        while time.time() < limite:
            try:
                with urllib.request.urlopen(self.base + '/api/v1/setup', timeout=5) as r:
                    if r.status == 200:
                        return
            except Exception:  # noqa: BLE001
                pass
            time.sleep(1)
        raise RuntimeError('écrans d\'essai injoignables')

    def stockages_en_base(self):
        return sorted(self.psql('select nom || \':\' || type from stockage', BASE_DB).split())

    def reglages_en_base(self):
        return self.psql('select reglages::text from stockage', BASE_DB) + self.psql('select * from stockage_secret', BASE_DB)

    def utilisateurs_en_base(self):
        return sorted(self.psql('select id from utilisateur', BASE_DB).split())

    def dossier_existe(self, chemin):
        return sh('docker', 'exec', self.serveur, 'test', '-d', chemin) == 0

    def journal(self):
        return subprocess.run(['docker', 'logs', self.serveur], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout


def compartiment(inst, nom):
    """Le compartiment du cas S62, posé par l'exploitant avant le setup (D-030 : S3 fourni par l'exploitant ; le test de
    RG-STOCKAGE-082 ne crée pas le compartiment) : créé dans le MinIO de la pile par son client mc, identifiants lus dans
    l'environnement du conteneur (jamais sur une ligne de commande)."""
    return sh('docker', 'exec', f'{inst.projet}-minio-1', 'sh', '-c',
              'MC_HOST_l="http://$MINIO_ROOT_USER:$MINIO_ROOT_PASSWORD@127.0.0.1:9000" mc mb --ignore-existing l/' + nom) == 0


def avant_setup(inst):
    """S64 : une base neuve n'a aucun stockage tant que le setup n'est pas fini ; tout le reste est refusé."""
    c = Client(inst.base)
    code, rep = c.appel('GET', '/setup')
    verif('installation neuve : setup requis', (code, rep.get('required')), (200, True))
    verif('S64 : aucun stockage en base avant la fin du setup (RG-STOCKAGE-124)', inst.stockages_en_base(), [])
    verif('S64 : aucun dossier <blobs>/default sur le volume', inst.dossier_existe(inst.blobs + '/default'), False)
    code, rep = c.appel('GET', '/storages')
    verif('avant le setup, l\'API des stockages est refusée (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    code, rep = c.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('étape « Storage » sans session de setup : 401', code, 401)


def ouvrir(inst):
    c = Client(inst.base)
    code, rep = c.appel('POST', '/setup/session', {'token': inst.jeton[:-1] + ('A' if inst.jeton[-1] != 'A' else 'B')})
    verif('jeton faux : 401 setup.token.invalid', (code, rep.get('code')), (401, 'setup.token.invalid'))
    code, etat = c.appel('POST', '/setup/session', {'token': inst.jeton})
    verif('jeton juste : session de setup ouverte', code, 200)
    return c, etat


def autres_etapes(c, ids, adresse, repos):
    """Les étapes des autres modules, avec des choix sobres (compte nominatif x014s.admin)."""
    mdp = 'x014s-' + secrets.token_hex(6) + '7'
    code, _ = c.appel('PUT', '/setup/steps/public-address', {'publicAddress': adresse})
    verif('public-address enregistrée', code, 200)
    c.appel('GET', '/setup/steps/encryption-key')
    code, _ = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('encryption-key confirmée', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/formats', {'formats': {f: True for f in FORMATS}})
    verif('formats enregistrés', code, 200)
    return mdp


def fin_des_etapes(c, ids, mdp, repos):
    if 'default-repositories' in ids:
        code, _ = c.appel('PUT', '/setup/steps/default-repositories', {'create': repos})
        verif(f'default-repositories enregistré (create {repos})', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/sign-in-sources', {'ldap': None, 'saml': None, 'oidc': None})
    verif('sign-in-sources : comptes locaux seuls', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/passwords-and-sessions', {
        'minimumLength': 12, 'requireUpperCase': False, 'requireLowerCase': False, 'requireDigit': True,
        'requireOther': False, 'sessionTimeoutMinutes': 30})
    verif('passwords-and-sessions enregistré', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/administrator-account', {
        'userId': 'x014s.admin', 'firstName': 'Essai', 'lastName': 'Stockage', 'email': 'x014s.admin@example.org', 'password': mdp})
    verif('administrator-account : x014s.admin', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/guest-access', {'enabled': False})
    verif('guest-access enregistré', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('email enregistré', code, 200)
    if 'updates' in ids:
        code, _ = c.appel('PUT', '/setup/steps/updates', {'enabled': False, 'url': None})
        verif('updates enregistré', code, 200)


def finir(inst, c):
    verif('S64 : toujours aucun stockage juste avant la fin', inst.stockages_en_base(), [])
    code, rep = c.appel('POST', '/setup/finish')
    verif('fin du setup', (code, rep.get('code')), (200, None))
    code, rep = c.appel('GET', '/setup')
    verif('après la fin : setup plus requis', (code, rep.get('required')), (200, False))
    code, rep = Client(inst.base).appel('POST', '/setup/session', {'token': inst.jeton})
    verif('après la fin : le jeton ne rouvre rien (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    code, rep = c.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('après la fin : l\'étape « Storage » ne s\'enregistre plus', code in (401, 409), True)
    for nom, secret in (('admin', 'x014s-' + secrets.token_hex(8)), ('admin', valeur_env('HANGAR_ADMIN_PASSWORD', 'x014s-repli'))):
        code, _ = Client(inst.base).appel('POST', '/session', {'username': nom, 'password': secret})
        verif(f'après le setup : « {nom} » ne se connecte pas (aucun compte par défaut)', code, 401)
    verif('après le setup : en base, seuls l\'administrateur nominatif et anonymous', inst.utilisateurs_en_base(),
          ['anonymous', 'x014s.admin'])


def connecter(inst, mdp):
    a = Client(inst.base)
    code, rep = a.appel('POST', '/session', {'username': 'x014s.admin', 'password': mdp})
    verif('l\'administrateur créé se connecte', (code, rep.get('authenticated')), (200, True))
    return a


def passe_fichier(inst):
    avant_setup(inst)
    c, etat = ouvrir(inst)
    ids = [e['id'] for e in etat.get('steps') or []]
    verif('mode compose ; étape « Storage » offerte, après « Formats »', (etat.get('deploymentMode'), 'storage' in ids,
          ids.index('storage') == ids.index('formats') + 1 if 'storage' in ids and 'formats' in ids else None),
          ('compose', True, True))
    stockage = (etat.get('draft') or {}).get('storage') or {}
    verif('RG-STOCKAGE-123 : préchoix « Shared folder » hors kubernetes', stockage.get('kind'), 'file')
    s3 = stockage.get('s3') or {}
    verif('RG-STOCKAGE-123 : champs S3 pré-remplis par le déploiement (MinIO de la pile), clé secrète masquée',
          ((s3.get('connection') or {}).get('address'), (s3.get('credentials') or {}).get('accessKeyId') == inst.s3_cle,
           (s3.get('credentials') or {}).get('secretAccessKey')), ('http://minio:9000', True, MASQUE))
    verif('la clé secrète du déploiement n\'est pas dans GET /setup', inst.s3_secret in json.dumps(etat), False)
    mdp = autres_etapes(c, ids, inst.base, False)

    code, rep = c.appel('PUT', '/setup/steps/storage', {'s3': None})
    verif('storage : kind absent → 400 sur kind', (code, [e[:2] for e in erreurs(rep)]), (400, [('kind', 'value.required')]))
    code, rep = c.appel('PUT', '/setup/steps/storage', {'kind': 's3', 's3': None})
    verif('storage : S3 sans réglages → 400 sur s3', (code, [e[:2] for e in erreurs(rep)]), (400, [('s3', 'value.required')]))
    code, rep = c.appel('POST', '/setup/steps/storage/test', {'kind': 'file', 's3': None})
    verif('« Test connection » du dossier partagé : 204, rien créé', (code, inst.dossier_existe(inst.blobs + '/default')), (204, False))
    code, _ = c.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('storage : « Shared folder » enregistré', code, 200)
    code, etat = c.appel('GET', '/setup')
    verif('brouillon : kind file', ((etat.get('draft') or {}).get('storage') or {}).get('kind'), 'file')
    verif('rien n\'est créé à l\'enregistrement de l\'étape', inst.stockages_en_base(), [])
    fin_des_etapes(c, ids, mdp, False)
    finir(inst, c)

    # S61 : stockage File « default », chemin « default », démarré, dossier créé.
    verif('S61 : en base, le seul stockage est default (file)', inst.stockages_en_base(), ['default:file'])
    verif('S61 : dossier <blobs>/default créé sur le volume', inst.dossier_existe(inst.blobs + '/default'), True)
    a = connecter(inst, mdp)
    code, rep = a.appel('GET', '/storages/default')
    verif('S61 : default de type file, chemin « default », démarré',
          (code, rep.get('kind'), (rep.get('file') or {}).get('path'), rep.get('status'), rep.get('s3')),
          (200, 'file', 'default', 'running', None))
    code, rep = a.appel('GET', '/storages')
    verif('S61 : la liste ne montre que default', (code, [s.get('name') for s in rep.get('items') or []]), (200, ['default']))


def s3_reglages(adresse, bucket, prefixe, cle, secret):
    return {'region': 'DEFAULT', 'bucket': bucket, 'prefix': prefixe,
            'credentials': {'accessKeyId': cle, 'secretAccessKey': secret},
            'connection': {'address': adresse, 'pathStyle': True}}


def passe_s3(inst):
    avant_setup(inst)
    c, etat = ouvrir(inst)
    ids = [e['id'] for e in etat.get('steps') or []]
    verif('mode kubernetes', etat.get('deploymentMode'), 'kubernetes')
    stockage = (etat.get('draft') or {}).get('storage') or {}
    verif('RG-STOCKAGE-123 : préchoix « S3 » en mode kubernetes (D-030)', stockage.get('kind'), 's3')
    s3 = stockage.get('s3') or {}
    verif('RG-STOCKAGE-123 : pré-rempli par le déploiement : adresse, compartiment, clé d\'accès ; clé secrète masquée',
          ((s3.get('connection') or {}).get('address'), s3.get('bucket'), (s3.get('credentials') or {}).get('accessKeyId') == inst.s3_cle,
           (s3.get('credentials') or {}).get('secretAccessKey')), ('http://minio:9000', 'hangar', True, MASQUE))
    mdp = autres_etapes(c, ids, 'https://hangar.example.org', True)
    prefixe = 'x014s-' + secrets.token_hex(4)
    verif('S62 : compartiment hangar-essai posé dans le MinIO de la pile (par l\'exploitant)', compartiment(inst, 'hangar-essai'), True)

    # S63 : service S3 injoignable : test et étape refusés avec le message du test, rien rangé.
    absent = s3_reglages('http://minio:9999', 'hangar-essai', prefixe, inst.s3_cle, inst.s3_secret)
    code, rep = c.appel('POST', '/setup/steps/storage/test', {'kind': 's3', 's3': absent})
    e = erreurs(rep)
    verif('S63 : « Test connection » vers un port sans service : 400 sur s3.bucket, « Connection failed: … »',
          (code, [x[:2] for x in e], bool(e) and (e[0][2] or '').startswith('Connection failed: ')),
          (400, [('s3.bucket', 'stockage.connection.failed')], True))
    code, rep2 = c.appel('PUT', '/setup/steps/storage', {'kind': 's3', 's3': absent})
    verif('S63 : « Next » refusé avec le même message', (code, erreurs(rep2)), (400, e))
    code, etat = c.appel('GET', '/setup')
    verif('S63 : rien rangé (le brouillon garde le pré-remplissage)',
          (((etat.get('draft') or {}).get('storage') or {}).get('s3') or {}).get('connection', {}).get('address'), 'http://minio:9000')
    meta = s3_reglages('http://169.254.169.254', 'hangar-essai', prefixe, inst.s3_cle, inst.s3_secret)
    code, rep = c.appel('POST', '/setup/steps/storage/test', {'kind': 's3', 's3': meta})
    verif('RG-STOCKAGE-123, RG-SOCLE-106 : adresse des métadonnées refusée, sur s3.connection.address',
          (code, [x[0] for x in erreurs(rep)]), (400, ['s3.connection.address']))
    faux = s3_reglages('http://minio:9000', 'hangar-essai', prefixe, inst.s3_cle, 'pas-la-bonne-cle-' + secrets.token_hex(4))
    code, rep = c.appel('PUT', '/setup/steps/storage', {'kind': 's3', 's3': faux})
    verif('mauvaise clé secrète : étape refusée sur s3.bucket, « Connection failed: The secret key does not match the access key. »',
          (code, erreurs(rep)), (400, [('s3.bucket', 'stockage.connection.failed',
                                        'Connection failed: The secret key does not match the access key.')]))

    # S62 : compartiment hangar-essai du MinIO de la pile ; « ******** » garde la clé secrète du déploiement.
    bon = s3_reglages('http://minio:9000', 'hangar-essai', prefixe, inst.s3_cle, MASQUE)
    code, rep = c.appel('POST', '/setup/steps/storage/test', {'kind': 's3', 's3': bon})
    if code != 204:
        print(f'(refus du test : {erreurs(rep)})', flush=True)
    verif('S62 : « Test connection » réussi (204) avec « ******** » : clé du déploiement gardée (RG-STOCKAGE-040)', code, 204)
    code, rep = c.appel('PUT', '/setup/steps/storage', {'kind': 's3', 's3': bon})
    verif('S62 : « Next » : étape enregistrée', code, 200)
    code, etat = c.appel('GET', '/setup')
    st = (etat.get('draft') or {}).get('storage') or {}
    verif('S62 : brouillon S3 hangar-essai, clé secrète rendue « ******** », jamais en clair',
          (st.get('kind'), (st.get('s3') or {}).get('bucket'), ((st.get('s3') or {}).get('credentials') or {}).get('secretAccessKey'),
           inst.s3_secret in json.dumps(etat)), ('s3', 'hangar-essai', MASQUE, False))
    verif('rien n\'est créé à l\'enregistrement de l\'étape', inst.stockages_en_base(), [])
    fin_des_etapes(c, ids, mdp, True)
    finir(inst, c)

    verif('S62 : en base, le seul stockage est default (s3)', inst.stockages_en_base(), ['default:s3'])
    verif('S62 : clé secrète absente en clair des réglages et des secrets en base', inst.s3_secret in inst.reglages_en_base(), False)
    a = connecter(inst, mdp)
    code, rep = a.appel('GET', '/storages/default')
    verif('S62 : default S3 démarré sur hangar-essai, préfixe du setup, clé secrète masquée',
          (code, rep.get('kind'), rep.get('status'), (rep.get('s3') or {}).get('bucket'), (rep.get('s3') or {}).get('prefix'),
           ((rep.get('s3') or {}).get('credentials') or {}).get('secretAccessKey'), inst.s3_secret in json.dumps(rep)),
          (200, 's3', 'running', 'hangar-essai', prefixe, MASQUE, False))
    code, rep = a.appel('GET', '/repositories')
    depots = rep.get('items') or []
    verif('RG-STOCKAGE-124 : les dépôts par défaut sont créés et rangés dans default',
          (code, len(depots) > 0, sorted({d.get('storageName') for d in depots if d.get('kind') != 'group'})),
          (200, True, ['default']))
    # Un fichier envoyé à un dépôt raw hosted rangé dans default arrive dans le compartiment, et se relit.
    code, rep = a.appel('POST', '/repositories', {'name': 'x014s-raw', 'format': 'raw', 'kind': 'hosted', 'online': True,
                                                   'storage': {'name': 'default', 'checkContentType': False},
                                                   'hosted': {'uploadPolicy': 'ALLOW'}, 'raw': {'contentDisposition': 'INLINE'}})
    if code != 201:
        print(f'(création du dépôt raw : {code} {json.dumps(rep)[:400]})', flush=True)
    verif('dépôt raw x014s-raw créé sur default', code, 201)
    contenu = ('x014s ' + secrets.token_hex(8)).encode()
    ident = ('x014s.admin', mdp)
    code, _ = a.brut('PUT', inst.base + '/repository/x014s-raw/essai/fichier.txt', contenu, 'text/plain', ident)
    verif('fichier envoyé au dépôt raw', code in (200, 201, 204), True)
    code, lu = a.brut('GET', inst.base + '/repository/x014s-raw/essai/fichier.txt', auth=ident)
    verif('fichier relu, même contenu', (code, lu == contenu), (200, True))
    objets = sh('docker', 'exec', f'{inst.projet}-minio-1', 'sh', '-c',
                f'ls -R /bitnami/minio/data/hangar-essai/{prefixe} 2>/dev/null || ls -R /data/hangar-essai/{prefixe} 2>/dev/null',
                sortie=True)
    verif('S62 : le fichier envoyé est écrit sous le préfixe du setup dans le compartiment hangar-essai du MinIO (objet .bytes)',
          '.bytes' in objets, True)


def passe_ecran(inst):
    avant_setup(inst)
    verif('compartiment hangar-essai posé dans le MinIO de la pile (par l\'exploitant)', compartiment(inst, 'hangar-essai'), True)
    mdp = 'x014s-' + secrets.token_hex(6) + '7'
    prefixe = 'x014s-ecran-' + secrets.token_hex(3)
    fichier = os.path.join(inst.dossier, 'ecran.env')
    with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write(f'BASE_URL={inst.base}\nHANGAR_X014_JETON={inst.jeton}\nHANGAR_X014_MDP={mdp}\nHANGAR_X014_PREFIXE={prefixe}\n')
    rapport = tempfile.mkdtemp(prefix='x014s-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/x014s.json npx playwright test --config exigences/X-014/playwright.stockage.config.ts '
              '--workers=1 --reporter=line,json')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', fichier, '-v', f'{PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(fichier)
    try:
        donnees = json.load(open(os.path.join(rapport, 'x014s.json'), encoding='utf-8'))
        stats = donnees.get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    verif('étape « Storage » à l\'écran (setup-stockage.etape.ts) : toutes les étapes vertes', resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])
    code, _ = Client(inst.base).appel('POST', '/session', {'username': 'admin', 'password': 'x014s-' + secrets.token_hex(8)})
    verif('après le setup à l\'écran : « admin » ne se connecte pas', code, 401)
    verif('après le setup à l\'écran : seul stockage en base : default (s3)', inst.stockages_en_base(), ['default:s3'])
    a = Client(inst.base)
    code, _ = a.appel('POST', '/session', {'username': 'x014s.ecran', 'password': mdp})
    verif('l\'administrateur créé à l\'écran se connecte', code, 200)
    code, rep = a.appel('GET', '/storages/default')
    verif('default S3 démarré sur le compartiment et le préfixe saisis à l\'écran',
          (code, rep.get('kind'), rep.get('status'), (rep.get('s3') or {}).get('bucket'), (rep.get('s3') or {}).get('prefix')),
          (200, 's3', 'running', 'hangar-essai', prefixe))


MODES = {'fichier': 'compose', 's3': 'kubernetes', 'ecran': 'compose'}
PASSES = {'fichier': passe_fichier, 's3': passe_s3, 'ecran': passe_ecran}


def hote(_base, _mdp, projet):
    inst = Installation(projet)
    passes = sys.argv[4:] or ['fichier', 's3', 'ecran']
    try:
        for p in passes:
            print(f'--- passe {p} (mode {MODES[p]}) : installation neuve sur {inst.base}', flush=True)
            inst.demarrer(MODES[p])
            PASSES[p](inst)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        inst.retirer()
        subprocess.run(['rm', '-rf', inst.dossier])
        print('installation d\'essai (serveur, écrans, volume, base) retirée', flush=True)
    print(f'setup-stockage : {ok} OK, {ko} en échec')
    return 1 if ko else 0


if len(sys.argv) < 4:
    sys.exit('usage : setup-stockage.py <base> <mot de passe admin> <projet> [fichier|s3|ecran]…')
sys.exit(hote(*sys.argv[1:4]))
