"""X-014, X-017, D-032, D-035 : l'assistant de setup d'une installation neuve, partie ADMIN (F-ADMIN-011, 028, 113 à 115,
153 à 163 ; RG-ADMIN-100 à RG-ADMIN-124 ; cas W01 à W22 et M01 à M09 de modules/admin/spec.md). Joué comme les
scénarios de Q-TRAITEMENTS-007 (fichier <preuves>/<F-…>/scenario).

Le setup ne se passe qu'une fois par base : la pile qui rejoue les preuves l'a déjà fini. Ce scénario monte donc, à côté
d'elle et sans la toucher, une installation neuve d'essai : un ou deux serveurs (image du serveur de la pile, réseau
interne de la pile, base vide dans le PostgreSQL de la pile, volume de données vide partagé, sans fichier de clés), un
jeu d'écrans par serveur (image des écrans de la pile, /api/ relayé à ce serveur, port publié sur 127.0.0.1), et un
fichier des versions d'essai (exigences/X-014-ADMIN/versions-essai.py, réseau interne seul, joint sans mandataire comme
les autres services de la pile). La version en service des serveurs d'essai est 1.3.2 (fichier de construction
d'essai, spring.info.build.location) ; le fichier des versions annonce 1.3.2, 1.4.0, 1.5.0-rc1 et « abc ».

Passes, chacune sur une base et un volume neufs :
1. « api » (deux serveurs, sans HANGAR_SETUP_TOKEN : W01 à W04, W06 à W10, W13 à W15, W17, W19 à W22, M01 à M04, M06,
   M09) : garde et sondes sur les deux instances, jeton tiré une fois et écrit par les deux journaux, jeton faux,
   cookie, XSRF, deux sessions, reprise sur l'autre instance, dépendance formats → dépôts, courriel de test, secret du
   brouillon, test du fichier des versions, étape devenue fausse, fin, garde levée sur les deux instances en 5 s, jeton
   refusé, plus aucun compte par défaut, ce que la fin a appliqué, contrôle des versions et ce qu'il envoie, bandeau ;
2. « ecran » (un serveur, jeton donné) : l'assistant à l'écran (Playwright, exigences/X-014-ADMIN/assistant-admin.ecran.ts,
   conteneur Playwright de [rejouer-preuves]) ; puis, par l'API, ce que les choix faits à l'écran ont donné ;
3. « modes » (un serveur à la fois) : W05 (jeton trop court), W11 (kubernetes), W12 (vm).

python3 setup-admin.py <base> <mot de passe admin> <projet> [api|ecran|modes]…, depuis l'hôte, dans le dépôt
hangar-deploiement de la pile. Mots de passe et jeton passés par fichiers d'environnement temporaires (600), jamais
affichés ni dans une ligne de commande. Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import http.cookiejar, json, os, pathlib, re, secrets, socket, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request

ICI = pathlib.Path(__file__).resolve().parent
PREUVES = ICI.parents[1]
IMG_PLAYWRIGHT = 'mcr.microsoft.com/playwright:v1.66.1-noble'
IMG_PYTHON = 'python:3.12-slim'
BASE_DB = 'hangar_x014a'
VERSION_ESSAI = '1.3.2'
FICHIER_VERSIONS = {'schemaVersion': 1, 'latest': '9.9.9', 'releases': [
    {'version': '1.3.2', 'date': '2026-11-02'},
    {'version': '1.4.0', 'date': '2027-01-15', 'notes': 'https://releases.example.org/releases/1.4.0', 'security': False},
    {'version': '1.5.0-rc1', 'date': '2027-02-01'},
    {'version': 'abc'}]}
GARDE = 'Hangar is not set up yet. Complete the setup wizard first.'
ETAPES_COMPOSE = ['public-address', 'encryption-key', 'formats', 'storage', 'default-repositories', 'sign-in-sources',
                  'passwords-and-sessions', 'administrator-account', 'guest-access', 'email', 'updates']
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


def fichier_prive(dossier, nom, lignes):
    chemin = os.path.join(dossier, nom)
    with open(os.open(chemin, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lignes) + '\n')
    return chemin


class Client:
    """Un navigateur minimal : cookies (session de setup, session de Hangar, XSRF-TOKEN), JSON. Les cookies de
    127.0.0.1 valent pour tous les ports : un même client parle aux deux instances avec la même session."""

    def __init__(self, base):
        self.base = base
        self.pot = http.cookiejar.CookieJar()
        self.ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.pot))
        self.entetes = None

    def appel(self, methode, chemin, corps=None, xsrf=True, base=None):
        entetes = {'Accept': 'application/json'}
        if corps is not None:
            entetes['Content-Type'] = 'application/json'
        jeton = next((c.value for c in self.pot if c.name == 'XSRF-TOKEN'), None)
        if xsrf and jeton and methode != 'GET':
            entetes['X-XSRF-TOKEN'] = jeton
        r = urllib.request.Request((base or self.base) + '/api/v1' + chemin, method=methode, headers=entetes,
                                   data=None if corps is None else json.dumps(corps).encode())
        try:
            with self.ouvreur.open(r, timeout=120) as rep:
                brut, code, self.entetes = rep.read(), rep.status, rep.headers
        except urllib.error.HTTPError as e:
            brut, code, self.entetes = e.read(), e.code, e.headers
        try:
            return code, (json.loads(brut) if brut else {})
        except ValueError:
            return code, {}

    def cookies_poses(self):
        return [v for k, v in (self.entetes.items() if self.entetes else []) if k.lower() == 'set-cookie']

    def texte(self, chemin, base=None):
        """GET d'une réponse en texte (contenu d'un fichier journal) : code HTTP et texte."""
        r = urllib.request.Request((base or self.base) + '/api/v1' + chemin, headers={'Accept': 'text/plain, */*'})
        try:
            with self.ouvreur.open(r, timeout=120) as rep:
                return rep.status, rep.read().decode('utf-8', 'replace')
        except urllib.error.HTTPError as e:
            return e.code, ''


def audit_complet(c, base=None):
    """Le journal d'audit de chaque instance, lu par l'API des journaux (F-ADMIN-050 et suivantes) : {instance: texte}."""
    code, rep = c.appel('GET', '/logs/instances', base=base)
    items = rep.get('items') if isinstance(rep, dict) else rep
    textes = {}
    for i in items or []:
        code, t = c.texte(f'/logs/instances/{urllib.parse.quote(str(i.get("id")))}/files/content?name=audit/audit.log&last=102400', base=base)
        textes[i.get('id')] = t if code == 200 else None
    return textes


def lignes_fin_du_setup(textes):
    lignes = []
    for t in textes.values():
        for l in (t or '').splitlines():
            try:
                j = json.loads(l)
            except ValueError:
                continue
            if isinstance(j, dict) and j.get('domain') == 'setup' and j.get('type') == 'finished':
                lignes.append(j)
    return lignes


def erreurs(rep):
    return [(e.get('field'), e.get('code'), e.get('message')) for e in (rep or {}).get('errors') or []]


def ids(etat):
    return [e['id'] for e in (etat or {}).get('steps') or []]


def etat_etape(etat, ident):
    return next((e.get('state') for e in (etat or {}).get('steps') or [] if e['id'] == ident), None)


class Installation:
    """Un ou deux serveurs neufs, leurs écrans et le fichier des versions d'essai, à côté de la pile."""

    def __init__(self, projet, mdp_admin):
        self.projet = projet
        modele = f'{projet}-backend-1-1'
        self.image = sh('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
        self.image_ecrans = sh('docker', 'inspect', '-f', '{{.Config.Image}}', f'{projet}-frontend-1-1', sortie=True).strip()
        env = [l for l in sh('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele, sortie=True).splitlines() if l]
        retires = ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG', 'LANGUAGE', 'LC_ALL', 'JAVA_VERSION',
                   'HANGAR_DB_URL', 'HANGAR_SETUP_TOKEN', 'HANGAR_ADMIN_PASSWORD', 'HANGAR_SECURITY_RANDOM_PASSWORD',
                   'HANGAR_DEPLOYMENT_MODE')
        garde = []
        for l in env:
            cle, _, val = l.partition('=')
            if cle in retires:
                continue
            # Le fichier des versions d'essai est un service du réseau interne : joint sans mandataire, comme
            # recepteur-webhooks (NO_PROXY et http.nonProxyHosts de la pile).
            if cle == 'NO_PROXY':
                val += ',versions-essai'
            if cle == 'JAVA_TOOL_OPTIONS':
                val = val.replace('-Dhttp.nonProxyHosts=', '-Dhttp.nonProxyHosts=versions-essai|')
            garde.append(f'{cle}={val}')
        self.env = garde
        self.db_user = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
        self.mdp_admin = mdp_admin
        self.pg = f'{projet}-postgres-1'
        self.rep = f'{projet}-repartiteur-1'
        self.prefixe = f'{projet}-x014a'
        self.volume = f'{projet}_x014a'
        self.dossier = tempfile.mkdtemp(prefix='x014a-')
        os.chmod(self.dossier, 0o755)
        self.versions = os.path.join(self.dossier, 'versions')
        os.makedirs(self.versions)
        os.chmod(self.versions, 0o777)
        self.serveurs = []
        self.bases = []

    # --- base, volumes, conteneurs
    def psql(self, sql, base='postgres'):
        return sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', base, '-c', sql, sortie=True)

    def conteneurs(self):
        return [n for n in sh('docker', 'ps', '-a', '--format', '{{.Names}}', sortie=True).split() if n.startswith(self.prefixe + '-')]

    def retirer(self):
        for n in self.conteneurs():
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', self.volume)
        sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', 'postgres', '-c',
           f'drop database if exists {BASE_DB} with (force)')
        self.serveurs, self.bases = [], []

    def demarrer(self, n=1, jeton=None, mode='compose', attendre=True, extra=(), garder_base=False):
        if garder_base:
            for c in self.conteneurs():
                sh('docker', 'rm', '-f', c)
            self.serveurs, self.bases = [], []
        else:
            self.retirer()
            if sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', 'postgres', '-c', f'create database {BASE_DB}'):
                raise RuntimeError('base d\'essai non créée')
            sh('docker', 'volume', 'create', self.volume, check=True)
        construction = os.path.join(self.dossier, 'build-info.properties')
        with open(construction, 'w', encoding='utf-8') as f:
            f.write(f'build.version={VERSION_ESSAI}\nbuild.time=2026-11-02T10\\:00\\:00Z\nbuild.revision=x014a\n'
                    'build.group=be.civadis.hangar\nbuild.artifact=hangar-backend\nbuild.name=hangar-backend\n')
        os.chmod(construction, 0o644)
        self.versions_demarrer()
        for i in range(1, n + 1):
            nom = f'{self.prefixe}-serveur-{i}'
            lignes = self.env + [f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_DB}', f'HANGAR_NOEUD=x014a-{i}',
                                 f'HANGAR_DEPLOYMENT_MODE={mode}', 'SPRING_INFO_BUILD_LOCATION=file:/essai/build-info.properties',
                                 # RG-SECURITE-151 : posé, il ne crée rien ; lu seulement par le contrôle de RG-ADMIN-117.
                                 f'HANGAR_ADMIN_PASSWORD={self.mdp_admin}']
            if jeton is not None:
                lignes.append(f'HANGAR_SETUP_TOKEN={jeton}')
            lignes += list(extra)
            fichier = fichier_prive(self.dossier, 'serveur.env', lignes)
            sh('docker', 'run', '-d', '--name', nom, '--network', f'{self.projet}_interne', '--network-alias', f'x014a-serveur-{i}',
               '-v', f'{self.volume}:/var/lib/hangar', '-v', f'{construction}:/essai/build-info.properties:ro',
               '--env-file', fichier, self.image, check=True)
            os.unlink(fichier)
            self.serveurs.append(nom)
            if not attendre:
                return
            self.attendre_sain(i)
            self.bases.append(self.ecrans(i))

    def attendre_sain(self, i, limite_s=420):
        limite = time.time() + limite_s
        while time.time() < limite:
            if sh('docker', 'exec', self.rep, 'curl', '-sf', f'http://x014a-serveur-{i}:8080/actuator/health') == 0:
                return
            if sh('docker', 'inspect', '-f', '{{.State.Running}}', self.serveurs[i - 1], sortie=True).strip() != 'true':
                raise RuntimeError(f'serveur d\'essai {i} arrêté')
            time.sleep(5)
        raise RuntimeError(f'serveur d\'essai {i} pas sain en {limite_s} s')

    def ecrans(self, i):
        port = port_libre()
        conf = os.path.join(self.dossier, f'x014a-{i}.conf')
        with open(conf, 'w', encoding='utf-8') as f:
            f.write('location /api/ {\n  proxy_pass http://x014a-serveur-%d:8080;\n  proxy_http_version 1.1;\n'
                    '  proxy_set_header Host $http_host;\n  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n'
                    '  proxy_set_header X-Forwarded-Proto $scheme;\n  proxy_set_header X-Forwarded-Host $http_host;\n'
                    '  proxy_set_header Connection "";\n  proxy_pass_header Server;\n}\n' % i)
        os.chmod(conf, 0o644)
        nom = f'{self.prefixe}-ecrans-{i}'
        sh('docker', 'create', '--name', nom, '--network', f'{self.projet}_interne', '-p', f'127.0.0.1:{port}:80',
           '-v', f'{conf}:/etc/nginx/hangar.d/x014a.conf:ro', self.image_ecrans, check=True)
        sh('docker', 'network', 'connect', f'{self.projet}_expose', nom, check=True)
        sh('docker', 'start', nom, check=True)
        base = f'http://127.0.0.1:{port}'
        limite = time.time() + 60
        while time.time() < limite:
            try:
                with urllib.request.urlopen(base + '/api/v1/setup', timeout=5) as r:
                    if r.status == 200:
                        return base
            except Exception:  # noqa: BLE001
                pass
            time.sleep(1)
        raise RuntimeError('écrans d\'essai injoignables')

    def versions_demarrer(self):
        for f in os.listdir(self.versions):
            os.unlink(os.path.join(self.versions, f))
        self.versions_ecrire(FICHIER_VERSIONS)
        with open(os.path.join(self.versions, 'page.html'), 'w', encoding='utf-8') as f:
            f.write('<html><body>not a version file</body></html>\n')
        script = ICI / 'versions-essai.py'
        sh('docker', 'run', '-d', '--name', f'{self.prefixe}-versions', '--network', f'{self.projet}_interne',
           '--network-alias', 'versions-essai', '--read-only', '-u', f'{os.getuid()}:{os.getgid()}',
           '-v', f'{self.versions}:/d', '-v', f'{script}:/s/versions-essai.py:ro', IMG_PYTHON,
           'python', '-I', '/s/versions-essai.py', '/d', '8099', check=True)

    def versions_ecrire(self, contenu):
        with open(os.path.join(self.versions, 'versions.json'), 'w', encoding='utf-8') as f:
            json.dump(contenu, f)
        for f in os.listdir(self.versions):
            os.chmod(os.path.join(self.versions, f), 0o666)

    def versions_journal(self, vider=False):
        chemin = os.path.join(self.versions, 'journal.jsonl')
        lignes = []
        if os.path.exists(chemin):
            with open(chemin, encoding='utf-8') as f:
                lignes = [json.loads(l) for l in f if l.strip()]
            if vider:
                os.unlink(chemin)
        return lignes

    # --- observations
    def journal(self, i=1):
        r = subprocess.run(['docker', 'logs', self.serveurs[i - 1]], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        return r.stdout

    def utilisateurs_en_base(self):
        return sorted(self.psql('select id from utilisateur', base=BASE_DB).split())

    def interne(self, i, chemin):
        """Code HTTP et corps d'un GET fait depuis le réseau interne, directement sur l'instance i (hors écrans)."""
        sortie = sh('docker', 'exec', self.rep, 'curl', '-s', '-w', '\n%{http_code}', f'http://x014a-serveur-{i}:8080{chemin}', sortie=True)
        corps, _, code = sortie.rpartition('\n')
        try:
            return int(code), json.loads(corps) if corps.strip() else {}
        except ValueError:
            return int(code or 0), {}


ADRESSE_VERSIONS = 'http://versions-essai:8099/versions.json'


def smtp_mailpit(mdp=None):
    return {'enabled': True, 'host': 'mailpit', 'port': 1025, 'useTruststore': False, 'username': 'x014a' if mdp else None,
            'password': mdp, 'fromAddress': 'hangar-x014a@example.org', 'subjectPrefix': None, 'startTlsEnabled': False,
            'startTlsRequired': False, 'sslOnConnectEnabled': False, 'sslCheckServerIdentityEnabled': False}


def mailpit_recus(destinataire):
    port = valeur_env('HANGAR_PORT_MAILPIT', '8025')
    url = f'http://127.0.0.1:{port}/api/v1/search?query=' + urllib.parse.quote(f'to:"{destinataire}"')
    try:
        with urllib.request.urlopen(url, timeout=10) as r:
            return json.loads(r.read()).get('messages_count', 0)
    except Exception:  # noqa: BLE001
        return -1


def sante_mot_de_passe_initial(c, base):
    code, rep = c.appel('GET', '/instances', base=base)
    items = rep.get('items') if isinstance(rep, dict) else rep
    for i in items or []:
        code, h = c.appel('GET', f'/health/{i.get("id")}', base=base)
        for ch in (h or {}).get('checks') or []:
            if ch.get('name') == 'Initial administrator password':
                return ch.get('healthy'), ch.get('message')
    return None, None


def passe_api(inst):
    # RG-ADMIN-103 : « Open {adresse} in a browser… » ; sans adresse de base ni HANGAR_PUBLIC_URL, « the public address of
    # Hangar » (essai X-013, hangar-backend 1b02e76 : jamais l'adresse interne de l'instance).
    jeton_long = re.compile(r'Hangar is not set up yet\. Open (.+?) in a browser and enter the setup token: (\S+)')
    inst.demarrer(n=2)
    b1, b2 = inst.bases

    # W03 : sans HANGAR_SETUP_TOKEN, un seul jeton tiré pour la grappe, écrit par les deux journaux (43 caractères).
    j1 = jeton_long.findall(inst.journal(1))
    j2 = jeton_long.findall(inst.journal(2))
    jeton = j1[0][1] if j1 else ''
    verif('W03 : les deux instances écrivent le même jeton, de 43 caractères (32 octets en base64url)',
          (bool(j1), bool(j2), j1[:1] and j2[:1] and j1[0][1] == j2[0][1], len(jeton)), (True, True, True, 43))

    # W02, W01 : sondes et garde, sur les deux instances.
    for n, b in ((1, b1), (2, b2)):
        c = Client(b)
        verif(f'W02 instance {n} : GET /setup sans session → required, pas de session',
              (lambda r: (r[0], r[1].get('required'), r[1].get('session'), r[1].get('steps')))(c.appel('GET', '/setup')), (200, True, False, None))
        verif(f'W02 instance {n} : /status et /status/writable servis pendant la garde',
              (c.appel('GET', '/status')[0], c.appel('GET', '/status/writable')[0]), (200, 200))
        code, rep = c.appel('GET', '/repositories')
        verif(f'W01 instance {n} : API refusée, 503 setup.required et son message', (code, rep.get('code'), rep.get('detail')), (503, 'setup.required', GARDE))
        code, rep = c.appel('POST', '/session', {'username': 'admin', 'password': inst.mdp_admin})
        verif(f'W01 instance {n} : connexion refusée (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
        code, rep = c.appel('GET', '/email')
        verif(f'W21 instance {n} : GET /email refusé avant le setup', (code, rep.get('code')), (503, 'setup.required'))
        code, rep = inst.interne(n, '/repository/maven-public/x/y.jar')
        verif(f'W01 instance {n} : accès client /repository refusé (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
        code, rep = inst.interne(n, '/v2/')
        verif(f'W01 instance {n} : /v2/ refusé (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    verif('F-ADMIN-028 : aucune capacité « onboarding-wizard » créée',
          inst.psql("select count(*) from capacite where type = 'onboarding-wizard'", base=BASE_DB).strip(), '0')
    verif('RG-ADMIN-116 : aucune configuration du courriel écrite au premier démarrage',
          inst.psql('select count(*) from admin_courriel', base=BASE_DB).strip(), '0')

    # W06 : jeton faux ; journal : avertissement avec l'IP, sans la valeur.
    a = Client(b1)
    faux = 'x014a-faux-' + secrets.token_hex(16)
    code, rep = a.appel('POST', '/setup/session', {'token': faux})
    verif('W06 : jeton faux → 401 setup.token.invalid « This setup token is not valid. »', (code, rep.get('code'), rep.get('detail')),
          (401, 'setup.token.invalid', 'This setup token is not valid.'))
    j = inst.journal(1)
    verif('W06 : avertissement au journal avec l\'adresse IP, sans la valeur saisie',
          (bool(re.search(r'WARN.*Wrong setup token entered from \d+\.\d+\.\d+\.\d+', j)), faux in j), (True, False))
    code, rep = a.appel('POST', '/setup/session', {'token': ''})
    verif('jeton vide → 400 setup.token.required « Enter the setup token. »', (code, erreurs(rep)),
          (400, [('token', 'setup.token.required', 'Enter the setup token.')]))

    # W04 / RG-ADMIN-104 : jeton juste, cookie de setup.
    code, etat = a.appel('POST', '/setup/session', {'token': jeton})
    cookie = next((c for c in a.cookies_poses() if c.startswith('HANGAR_SETUP=')), '')
    verif('RG-ADMIN-104 : jeton juste → 200, cookie HANGAR_SETUP HttpOnly, SameSite=Strict, sans Secure en HTTP',
          (code, 'HttpOnly' in cookie, 'SameSite=Strict' in cookie, 'Secure' in cookie), (200, True, True, False))
    verif('RG-ADMIN-108 : mode compose ; étapes dans l\'ordre de RG-ADMIN-101, sans certificat hors VM ; reprise à la première',
          (etat.get('deploymentMode'), [i for i in ids(etat) if i != 'review'], etat.get('currentStep')),
          ('compose', ETAPES_COMPOSE, 'public-address'))
    code, rep = a.appel('PUT', '/setup/steps/public-address', {'publicAddress': b1}, xsrf=False)
    verif('XSRF : une étape sans X-XSRF-TOKEN est refusée (403)', code, 403)

    # Étapes 1 à 4 sur l'instance 1.
    code, _ = a.appel('PUT', '/setup/steps/public-address', {'publicAddress': b1})
    verif('public-address enregistrée (instance 1)', code, 200)
    code, cle = a.appel('GET', '/setup/steps/encryption-key')
    code, _ = a.appel('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('encryption-key confirmée (instance 1)', code, 200)
    code, _ = a.appel('PUT', '/setup/steps/formats', {'formats': {f: True for f in FORMATS}})
    verif('formats enregistrés (instance 1)', code, 200)
    code, _ = a.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('storage enregistré (instance 1)', code, 200)
    verif('RG-ADMIN-102 : rien n\'agit avant la fin (aucun stockage en base)',
          inst.psql('select count(*) from stockage', base=BASE_DB).strip(), '0')

    # W08 : la même session, servie par l'autre instance, reprend à l'étape 5 avec les valeurs du brouillon.
    code, etat = a.appel('GET', '/setup', base=b2)
    verif('W08 : reprise sur l\'instance 2 à « default-repositories », adresse publique du brouillon remise',
          (code, etat.get('currentStep'), ((etat.get('draft') or {}).get('publicAddress') or {}).get('publicAddress')
           if isinstance((etat.get('draft') or {}).get('publicAddress'), dict) else (etat.get('draft') or {}).get('publicAddress')),
          (200, 'default-repositories', b1))
    verif('W08 : étapes 1 à 4 validées', [etat_etape(etat, i) for i in ETAPES_COMPOSE[:4]], ['valid'] * 4)

    # Étapes 5 à 9 sur l'instance 2.
    mdp_admin = 'Essai-' + secrets.token_hex(3)
    compte = {'userId': 'x014a.alice', 'firstName': 'Alice', 'lastName': 'Essai', 'email': 'x014a.alice@example.org', 'password': mdp_admin}
    pas = [('default-repositories', {'create': True}), ('sign-in-sources', {'ldap': None, 'saml': None, 'oidc': None}),
           ('passwords-and-sessions', {'minimumLength': 12, 'requireUpperCase': False, 'requireLowerCase': False,
                                       'requireDigit': False, 'requireOther': False, 'sessionTimeoutMinutes': 30}),
           ('administrator-account', compte), ('guest-access', {'enabled': False})]
    for e, corps in pas:
        code, rep = a.appel('PUT', f'/setup/steps/{e}', corps, base=b2)
        verif(f'{e} enregistrée (instance 2)', (code, erreurs(rep)), (200, []))

    # W07 : un second navigateur saisit le jeton ; le premier reçoit 401 setup.session.ended ; le brouillon reste.
    b = Client(b2)
    code, etat_b = b.appel('POST', '/setup/session', {'token': jeton})
    verif('W07 : le navigateur B ouvre une session et reprend à « email »', (code, etat_b.get('currentStep')), (200, 'email'))
    code, rep = a.appel('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('W07 : A reçoit 401 setup.session.ended et son message', (code, rep.get('code'), rep.get('detail')),
          (401, 'setup.session.ended', 'Someone else started the setup with the token. This session has ended.'))

    # W10 : formats sans maven2 → plus d'étape « Default repositories » ; de retour → à revalider.
    avant = len(ids(etat_b))
    code, etat = b.appel('PUT', '/setup/steps/formats', {'formats': dict({f: True for f in FORMATS}, maven2=False)})
    code, etat = b.appel('GET', '/setup')
    verif('W10 : sans maven2, l\'étape « default-repositories » disparaît (une étape de moins)',
          ('default-repositories' in ids(etat), len(ids(etat))), (False, avant - 1))
    b.appel('PUT', '/setup/steps/formats', {'formats': {f: True for f in FORMATS}})
    code, etat = b.appel('GET', '/setup')
    verif('W10 : maven2 de retour : « default-repositories » revient, à revalider ou à faire',
          etat_etape(etat, 'default-repositories') in ('to-revalidate', 'to-do'), True)
    code, _ = b.appel('PUT', '/setup/steps/default-repositories', {'create': True})
    verif('default-repositories revalidée', code, 200)

    # W19 : courriel de test vers Mailpit, rien n'est enregistré.
    dest = f'x014a.{secrets.token_hex(4)}@example.org'
    code, rep = b.appel('POST', '/setup/steps/email/test', {'recipient': dest, 'smtp': smtp_mailpit()})
    time.sleep(2)
    verif('W19 : « Send test email » réussi, un courriel reçu par Mailpit', (code, rep.get('success'), mailpit_recus(dest)), (200, True, 1))
    code, etat = b.appel('GET', '/setup')
    verif('W19 : le test n\'enregistre rien (courriel toujours « plus tard » dans le brouillon)',
          ((etat.get('draft') or {}).get('email') or {}).get('sendEmail'), False)
    code, rep = b.appel('POST', '/setup/steps/email/test', {'recipient': 'pas-un-courriel', 'smtp': smtp_mailpit()})
    verif('RG-ADMIN-109 : destinataire invalide refusé', (code, [e[:2] for e in erreurs(rep)]), (400, [('recipient', 'value.email.invalid')]))

    # W09 : étape « Email » en SMTP avec un mot de passe : jamais rendu.
    mdp_smtp = 'mdp-essai-' + secrets.token_hex(4)
    code, rep = b.appel('PUT', '/setup/steps/email', {'sendEmail': True, 'smtp': dict(smtp_mailpit(mdp_smtp), port=70000)})
    verif('RG-ADMIN-109 : port SMTP hors plage refusé « Enter a port from 1 to 65535. »', (code, [(e[0], e[2]) for e in erreurs(rep)]),
          (400, [('smtp.port', 'Enter a port from 1 to 65535.')]))
    code, _ = b.appel('PUT', '/setup/steps/email', {'sendEmail': True, 'smtp': smtp_mailpit(mdp_smtp)})
    verif('email (SMTP Mailpit, avec mot de passe) enregistrée', code, 200)
    code, etat = b.appel('GET', '/setup')
    smtp = (((etat.get('draft') or {}).get('email') or {}).get('smtp')) or {}
    verif('W09 : le mot de passe SMTP n\'est jamais rendu ; le brouillon dit qu\'il est enregistré',
          (mdp_smtp in json.dumps(etat), smtp.get('passwordSet'), smtp.get('password')), (False, True, None))

    # Étape « Updates » : test sans rien enregistrer, refus d'une adresse, enregistrement.
    inst.versions_journal(vider=True)
    code, rep = b.appel('POST', '/setup/steps/updates/test', {'enabled': True, 'url': ADRESSE_VERSIONS})
    verif('RG-ADMIN-110 : « Test » lit le fichier : « Latest version: 1.4.0. » (préversion et « abc » ignorées)',
          (code, rep.get('success'), rep.get('latestVersion'), rep.get('message')), (200, True, '1.4.0', 'Latest version: 1.4.0.'))
    code, rep = b.appel('POST', '/setup/steps/updates/test', {'enabled': True, 'url': 'http://versions-essai:8099/page.html'})
    verif('RG-ADMIN-110 : un fichier illisible le dit, sans refus', (code, rep.get('success'), rep.get('message')),
          (200, False, 'The version file could not be read.'))
    code, rep = b.appel('PUT', '/setup/steps/updates', {'enabled': True, 'url': 'pas une adresse'})
    verif('RG-ADMIN-110 : adresse invalide refusée', (code, [e[:2] for e in erreurs(rep)]), (400, [('url', 'value.url.invalid')]))
    code, _ = b.appel('PUT', '/setup/steps/updates', {'enabled': True, 'url': ADRESSE_VERSIONS})
    verif('updates enregistrée (contrôle actif, adresse d\'essai)', code, 200)
    verif('RG-ADMIN-119 : le setup pas fini, aucun contrôle périodique (seuls les deux « Test »)',
          len(inst.versions_journal()), 2)

    # W17 : la politique passe à 16 caractères ; le compte saisi (12) devient faux.
    code, _ = b.appel('PUT', '/setup/steps/passwords-and-sessions', dict(pas[2][1], minimumLength=16))
    code, etat = b.appel('GET', '/setup')
    verif('RG-ADMIN-102 : la politique changée remet « administrator-account » à revalider',
          etat_etape(etat, 'administrator-account'), 'to-revalidate')
    code, rep = b.appel('POST', '/setup/finish')
    verif('W17 : « Finish » → 400 setup.step.invalid, étape administrator-account, « Step Administrator account needs your attention. »',
          (code, rep.get('code'), rep.get('step'), rep.get('detail')),
          (400, 'setup.step.invalid', 'administrator-account', 'Step Administrator account needs your attention.'))
    verif('W17 : rien n\'est appliqué (seul anonymous en base, setup requis)',
          (inst.utilisateurs_en_base(), Client(b1).appel('GET', '/setup')[1].get('required')), (['anonymous'], True))
    b.appel('PUT', '/setup/steps/passwords-and-sessions', pas[2][1])
    code, _ = b.appel('PUT', '/setup/steps/administrator-account', compte)
    verif('administrator-account revalidée', code, 200)

    # W13 : fin.
    code, rep = b.appel('POST', '/setup/finish')
    efface = any(c.startswith('HANGAR_SETUP=') and 'Max-Age=0' in c for c in b.cookies_poses())
    verif('W13 : « Finish » → 200, administrateur x014a.alice, cookie de setup effacé',
          (code, rep.get('administrator'), bool(rep.get('finishedAt')), efface), (200, 'x014a.alice', True, True))
    t0 = time.time()

    # W15 : garde levée sur les deux instances en 5 s au plus.
    ouvertes = {}
    while time.time() - t0 < 5 and len(ouvertes) < 2:
        for n, base in ((1, b1), (2, b2)):
            if n not in ouvertes:
                code, rep = Client(base).appel('POST', '/session', {'username': 'x014a.alice', 'password': mdp_admin})
                if code == 200:
                    ouvertes[n] = round(time.time() - t0, 1)
        time.sleep(0.2)
    verif('W15 : x014a.alice se connecte sur les deux instances dans les 5 s', sorted(ouvertes), [1, 2])
    for n, base in ((1, b1), (2, b2)):
        code, rep = Client(base).appel('GET', '/setup')
        verif(f'RG-ADMIN-108 instance {n} : après la fin, required false et rien d\'autre', (code, rep.get('required'), rep.get('steps')), (200, False, None))

    # W14 : jeton et ancienne session refusés.
    code, rep = Client(b2).appel('POST', '/setup/session', {'token': jeton})
    verif('W14 : le jeton ne rouvre rien : 409 setup.finished « Hangar is already set up. »', (code, rep.get('code'), rep.get('detail')),
          (409, 'setup.finished', 'Hangar is already set up.'))
    code, rep = b.appel('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('W14 : une étape après la fin → 409 setup.finished', (code, rep.get('code')), (409, 'setup.finished'))
    verif('RG-ADMIN-100, RG-ADMIN-105 : état « fini » avec l\'administrateur ; jeton et session supprimés de la base',
          inst.psql("select etat || '|' || coalesce(administrateur, '') || '|' || (jeton is null) || '|' || (session is null) "
                    "|| '|' || (fini_le is not null) from admin_setup", base=BASE_DB).strip(), 'fini|x014a.alice|true|true|true')
    verif('RG-ADMIN-102 : brouillon supprimé à la fin', inst.psql('select count(*) from admin_setup_etape', base=BASE_DB).strip(), '0')

    # Plus aucun compte par défaut (X-014, RG-ADMIN-112).
    for nom, secret in (('admin', inst.mdp_admin),):
        code, _ = Client(b1).appel('POST', '/session', {'username': nom, 'password': secret})
        verif(f'RG-ADMIN-112 : « {nom} » ne se connecte pas', code, 401)
    verif('W13 : en base, seuls x014a.alice et anonymous', inst.utilisateurs_en_base(), ['anonymous', 'x014a.alice'])

    # W13 : ce que la fin a appliqué.
    al = Client(b1)
    code, _ = al.appel('POST', '/session', {'username': 'x014a.alice', 'password': mdp_admin})
    code, rep = al.appel('GET', '/storages')
    items = rep.get('items') if isinstance(rep, dict) else rep
    verif('W13 : stockage « default » créé par la fin', [s.get('name') for s in items or []], ['default'])
    code, rep = al.appel('GET', '/repositories')
    items = rep.get('items') if isinstance(rep, dict) else rep
    verif('W13 : les quatre dépôts maven par défaut', sorted(r.get('name') for r in items or []),
          ['maven-central', 'maven-public', 'maven-releases', 'maven-snapshots'])
    code, rep = al.appel('GET', '/email')
    verif('F-ADMIN-011, RG-ADMIN-109 : courriel enregistré à la fin, envoi actif vers Mailpit, mot de passe jamais rendu',
          (code, rep.get('enabled'), rep.get('host'), rep.get('port'), rep.get('fromAddress'), mdp_smtp in json.dumps(rep)),
          (200, True, 'mailpit', 1025, 'hangar-x014a@example.org', False))
    sain, message = sante_mot_de_passe_initial(al, b1)
    verif('W22, F-ADMIN-153 : « Initial administrator password » sain, « No initial administrator password: … »',
          (sain, message), (True, 'No initial administrator password: the administrator account was created by the setup wizard.'))
    code, rep = al.appel('GET', '/capabilities')
    items = rep.get('items') if isinstance(rep, dict) else rep
    verif('F-ADMIN-028 : aucune capacité « onboarding-wizard » visible',
          [c for c in items or [] if 'onboarding' in json.dumps(c).lower()], [])
    for chemin in ('/onboarding', '/onboarding/admin-password'):
        code, _ = al.appel('GET', chemin)
        verif(f'F-ADMIN-113, F-ADMIN-114 : {chemin} n\'existe plus (404)', code, 404)
    code, rep = al.appel('GET', '/ui/state')
    valeurs = rep.get('values') or {}
    verif('F-ADMIN-113 : plus de clés d\'état onboardingRequired ni initialPasswordFile',
          ('onboardingRequired' in valeurs, 'initialPasswordFile' in valeurs), (False, False))
    code, rep = al.appel('GET', '/security/anonymous')
    verif('F-ADMIN-115 : accès invité refusé, comme choisi à l\'étape « Guest access »', (code, rep.get('enabled')), (200, False))

    # Q-SECURITE-013, RG-SECURITE-153, RG-ADMIN-111, F-ADMIN-158, F-SECURITE-117 (cas C115, C116) : la fin du setup écrit
    # une seule ligne d'audit « installation terminée », au nom de l'assistant ; le « Finish » refusé de W17 n'en a écrit
    # aucune. Journal d'audit des deux instances, lu par l'API des journaux avec le compte créé.
    limite, lignes, textes = time.time() + 15, [], {}
    while time.time() < limite:
        textes = audit_complet(al)
        lignes = lignes_fin_du_setup(textes)
        if lignes:
            break
        time.sleep(1)
    verif('C115 : audit.log des deux instances lisible par l\'API (200)', (len(textes), None in textes.values()), (2, False))
    ligne = lignes[0] if lignes else {}
    attr = ligne.get('attributes') or {}
    verif('C115, C116 : une seule ligne setup / finished (rien pour le « Finish » refusé de W17)', len(lignes), 1)
    verif('C115 : contexte system, initiateur setup-wizard/<adresse IP>',
          (ligne.get('context'), bool(re.fullmatch(r'setup-wizard/[0-9a-fA-F.:]+', ligne.get('initiator') or ''))), ('system', True))
    verif('C115 : compte créé et rôle administrateur',
          (attr.get('administrator'), attr.get('administratorName'), attr.get('administratorEmail'), attr.get('administratorRoles')),
          ('x014a.alice', 'Alice Essai', 'x014a.alice@example.org', 'hangar-admin'))
    verif('C115 : choix de sécurité (royaumes, annuaire, SSO, invités, politique, session, clé, certificat)',
          (attr.get('realms'), attr.get('ldap'), attr.get('ldapUrl'), attr.get('sso'), attr.get('anonymousAccess'),
           attr.get('passwordMinimumLength'), attr.get('passwordRequireDigit'), attr.get('passwordPolicyFromDeployment'),
           attr.get('sessionTimeoutMinutes'), bool(attr.get('encryptionKeyId')), attr.get('encryptionKeySource'),
           attr.get('httpsCertificate')),
          ('local', '', '', '', 'false', '12', 'false', 'false', '30', True, 'hangar', ''))
    verif('C115 : tous les attributs sont du texte', all(isinstance(v, str) for v in attr.values()) and bool(attr), True)
    valeur_cle = (cle or {}).get('key') or (((cle or {}).get('values') or {}).get('key') if isinstance((cle or {}).get('values'), dict) else None)
    secrets_saisis = [s for s in (mdp_admin, mdp_smtp, jeton, inst.mdp_admin, valeur_cle) if s]
    tout = '\n'.join(t or '' for t in textes.values())
    verif('C115 : aucun secret (mots de passe saisis, jeton, valeur de la clé) dans la ligne ni dans tout audit.log',
          (len(secrets_saisis), any(s in json.dumps(ligne) for s in secrets_saisis), any(s in tout for s in secrets_saisis)),
          (5, False, False))

    # Contrôle des versions (F-ADMIN-160 à 163 ; M01 à M04, M06, M09).
    code, rep = al.appel('GET', '/updates')
    verif('F-ADMIN-160 : réglages de l\'étape « Updates » enregistrés ; version en service 1.3.2 ; mode compose',
          (code, (rep.get('settings') or {}).get('enabled'), (rep.get('settings') or {}).get('url'), rep.get('installedVersion'), rep.get('deploymentMode')),
          (200, True, ADRESSE_VERSIONS, VERSION_ESSAI, 'compose'))
    inst.versions_journal(vider=True)
    code, rep = al.appel('POST', '/updates/check')
    chk = (rep.get('check') if 'check' in rep else rep) or {}
    verif('M01 : « Check now » → New version available, dernière 1.4.0',
          (code, chk.get('state'), chk.get('message'), (chk.get('latest') or {}).get('version')), (200, 'new-version', 'New version available', '1.4.0'))
    req = inst.versions_journal(vider=True)
    e = (req[0] if req else {}).get('entetes') or {}
    verif('M02 : une seule requête GET, sans cookie, sans Authorization, sans paramètre, User-Agent « Hangar »',
          (len(req), (req[0] if req else {}).get('methode'), (req[0] if req else {}).get('requete'), 'cookie' in e, 'authorization' in e,
           e.get('user-agent')), (1, 'GET', '', False, False, 'Hangar'))
    code, rep = al.appel('GET', '/ui/state')
    nv = (rep.get('values') or {}).get('newVersion') or {}
    verif('M06, F-ADMIN-162 : clé d\'état newVersion pour l\'administrateur (1.4.0, en service 1.3.2)',
          (code, json.dumps(nv).count('1.4.0') > 0), (200, True))
    lecteur = {'userId': 'x014a.lecteur', 'firstName': 'Lecteur', 'lastName': 'Essai', 'email': 'x014a.lecteur@example.org',
               'status': 'active', 'password': 'Lecteur-' + secrets.token_hex(4), 'roles': ['hangar-anonymous']}
    code, _ = al.appel('POST', '/security/local-users', lecteur)
    lc = Client(b2)
    lc.appel('POST', '/session', {'username': lecteur['userId'], 'password': lecteur['password']})
    code, rep = lc.appel('GET', '/ui/state')
    verif('M06 : pas de clé newVersion pour un utilisateur sans droit complet', (code, 'newVersion' in (rep.get('values') or {})), (200, False))
    code, rep = lc.appel('GET', '/updates')
    verif('RG-ADMIN-123 : écran Updates refusé sans settings:read (403)', code, 403)
    al.appel('DELETE', '/security/users/local/x014a.lecteur')

    code, rep = al.appel('PUT', '/updates/settings', {'enabled': True, 'url': 'http://versions-essai:8099/page.html'})
    verif('RG-ADMIN-120 : réglages enregistrés', code, 200)
    code, rep = al.appel('POST', '/updates/check')
    chk = (rep.get('check') if 'check' in rep else rep) or {}
    verif('M04 : fichier illisible → « Check failed: The version file could not be read. », dernière version gardée',
          (chk.get('state'), chk.get('message'), (chk.get('latest') or {}).get('version')),
          ('failed', 'Check failed: The version file could not be read.', '1.4.0'))
    code, rep = al.appel('GET', '/health')
    verif('M04 : les contrôles de santé restent lisibles (200)', code, 200)
    inst.versions_journal(vider=True)
    al.appel('PUT', '/updates/settings', {'enabled': False, 'url': ADRESSE_VERSIONS})
    code, rep = al.appel('POST', '/updates/check')
    verif('M03 : contrôle coupé → 409 update.check-off « Turn on the version check first. », aucune requête',
          (code, rep.get('code'), rep.get('detail'), len(inst.versions_journal())), (409, 'update.check-off', 'Turn on the version check first.', 0))
    code, rep = al.appel('GET', '/ui/state')
    verif('RG-ADMIN-122 : contrôle coupé, plus de bandeau', 'newVersion' in (rep.get('values') or {}), False)

    al.appel('PUT', '/updates/settings', {'enabled': True, 'url': ADRESSE_VERSIONS})
    al.appel('POST', '/updates/check')
    code, rep = al.appel('POST', '/ui/password-confirmations', {'username': 'x014a.alice', 'password': mdp_admin})
    ticket = rep.get('ticket')
    code, rep = al.appel('POST', '/updates/runs', {'ticket': ticket})
    verif('M09, F-ADMIN-164 : hors VM, « Update » refusé 409 update.not-available et son message',
          (code, rep.get('code'), rep.get('detail')), (409, 'update.not-available', 'One-click update is only available on a VM installation.'))


def passe_ecran(inst):
    jeton = 'x014a-' + secrets.token_urlsafe(32)
    inst.demarrer(n=1, jeton=jeton)
    base = inst.bases[0]
    j = inst.journal(1)
    verif('W04 : jeton donné (HANGAR_SETUP_TOKEN) écrit au journal tel quel', f'enter the setup token: {jeton}' in j, True)
    mdp = 'Ecran-' + secrets.token_hex(4) + 'aA1!'
    fichier = fichier_prive(inst.dossier, 'ecran.env', [f'BASE_URL={base}', f'HANGAR_X014A_JETON={jeton}', f'HANGAR_X014A_MDP={mdp}',
                                                       f'HANGAR_X014A_VERSIONS={ADRESSE_VERSIONS}'])
    rapport = tempfile.mkdtemp(prefix='x014a-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/x014a.json npx playwright test --config exigences/X-014-ADMIN/playwright.config.ts '
              '--workers=1 --reporter=line,json')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', fichier, '-v', f'{PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(fichier)
    try:
        donnees = json.load(open(os.path.join(rapport, 'x014a.json'), encoding='utf-8'))
        stats = donnees.get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    verif('assistant à l\'écran (assistant-admin.ecran.ts) : jeton, chaque étape, récapitulatif, fin, connexion, Updates, bandeau',
          resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])

    verif('après le setup à l\'écran : seuls l\'administrateur créé et anonymous', inst.utilisateurs_en_base(), ['anonymous', 'x014a.ecran'])
    code, _ = Client(base).appel('POST', '/session', {'username': 'admin', 'password': inst.mdp_admin})
    verif('après le setup à l\'écran : « admin » ne se connecte pas', code, 401)
    a = Client(base)
    a.appel('POST', '/session', {'username': 'x014a.ecran', 'password': mdp})
    code, rep = a.appel('GET', '/email')
    verif('W21 : « Set up email later » → envoi désactivé, localhost:25, hangar@example.org',
          (code, rep.get('enabled'), rep.get('host'), rep.get('port'), rep.get('fromAddress')), (200, False, 'localhost', 25, 'hangar@example.org'))
    code, rep = a.appel('GET', '/repositories')
    items = rep.get('items') if isinstance(rep, dict) else rep
    verif('valeurs proposées : dépôts maven par défaut créés', sorted(r.get('name') for r in items or []),
          ['maven-central', 'maven-public', 'maven-releases', 'maven-snapshots'])
    code, rep = a.appel('GET', '/updates')
    verif('RG-ADMIN-110 : réglages choisis à l\'écran (actif, adresse d\'essai)',
          ((rep.get('settings') or {}).get('enabled'), (rep.get('settings') or {}).get('url')), (True, ADRESSE_VERSIONS))


def passe_modes(inst):
    # W05 : jeton trop court : démarrage refusé avec le message.
    inst.demarrer(n=1, jeton='court', attendre=False)
    limite = time.time() + 240
    while time.time() < limite and sh('docker', 'inspect', '-f', '{{.State.Running}}', inst.serveurs[0], sortie=True).strip() == 'true':
        time.sleep(3)
    verif('W05 : HANGAR_SETUP_TOKEN trop court → démarrage refusé, « HANGAR_SETUP_TOKEN must be at least 32 characters long. »',
          (sh('docker', 'inspect', '-f', '{{.State.Running}}', inst.serveurs[0], sortie=True).strip(),
           'HANGAR_SETUP_TOKEN must be at least 32 characters long.' in inst.journal(1)), ('false', True))
    # W18, F-ADMIN-165, RG-ADMIN-113 : base d'avant X-014. Les migrations s'arrêtent avant V18_40 (spring.flyway.target 17.21, la dernière avant),
    # « admin » est posé comme le faisait l'ancien premier démarrage ; puis la version en service démarre, jeton posé.
    jeton = 'x014a-' + secrets.token_urlsafe(32)
    inst.demarrer(n=1, attendre=False, extra=['SPRING_FLYWAY_TARGET=17.21'])
    limite = time.time() + 300
    while time.time() < limite and inst.psql("select count(*) from flyway_schema_history where version = '17.21' and success",
                                             base=BASE_DB).strip() != '1':
        time.sleep(3)
    sh('docker', 'rm', '-f', inst.serveurs[0])
    verif('W18 : base d\'avant X-014 posée (migrations jusqu\'à 17.21, pas d\'état du setup)',
          inst.psql("select count(*) from information_schema.tables where table_name = 'admin_setup'", base=BASE_DB).strip(), '0')
    ancien = 'Ancien-' + secrets.token_hex(6)
    inst.psql('create extension if not exists pgcrypto', base=BASE_DB)
    inst.psql("insert into utilisateur (id, nom_affiche, courriel, mot_de_passe, prenom, nom) values ('admin', 'Administrator', "
              f"'admin@example.org', '{{bcrypt}}' || crypt('{ancien}', gen_salt('bf', 10)), 'Administrator', 'User')", base=BASE_DB)
    inst.demarrer(n=1, jeton=jeton, garder_base=True)
    j = inst.journal(1)
    verif('W18 : setup « fini » d\'office, aucun jeton en base',
          inst.psql("select etat || '|' || (jeton is null) from admin_setup", base=BASE_DB).strip(), 'fini|true')
    verif('W18 : HANGAR_SETUP_TOKEN posé : ignoré, avec l\'avertissement ; aucun jeton écrit au journal',
          ('HANGAR_SETUP_TOKEN is set but Hangar is already set up: it is ignored. Remove it.' in j, 'enter the setup token' in j, jeton in j),
          (True, False, False))
    c = Client(inst.bases[0])
    verif('W18 : GET /setup → required false', c.appel('GET', '/setup')[1].get('required'), False)
    code, rep = c.appel('POST', '/setup/session', {'token': jeton})
    verif('W18 : le jeton posé n\'ouvre rien (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    code, rep = c.appel('POST', '/session', {'username': 'admin', 'password': ancien})
    verif('W18 : « admin » se connecte comme avant', (code, rep.get('authenticated')), (200, True))

    for mode, avec, total in (('kubernetes', False, 12), ('vm', True, 13)):
        jeton = 'x014a-' + secrets.token_urlsafe(32)
        inst.demarrer(n=1, jeton=jeton, mode=mode)
        c = Client(inst.bases[0])
        code, etat = c.appel('POST', '/setup/session', {'token': jeton})
        liste = ids(etat)
        compte = len(liste) + (0 if 'review' in liste else 1)
        cas = 'W12' if avec else 'W11'
        quoi = 'présente après l\'adresse' if avec else 'absente'
        verif(f'{cas} : mode {mode} : étape « https-certificate » {quoi}, {total} étapes avec « Review »',
              (etat.get('deploymentMode'), 'https-certificate' in liste, liste[1] == 'https-certificate' if avec else True, compte),
              (mode, avec, True, total))


def hote(_base, mdp, projet):
    inst = Installation(projet, mdp or valeur_env('HANGAR_ADMIN_PASSWORD', secrets.token_hex(12)))
    passes = [a for a in sys.argv[4:]] or ['api', 'ecran', 'modes']
    try:
        for p in passes:
            print(f'--- passe {p} : installation neuve', flush=True)
            {'api': passe_api, 'ecran': passe_ecran, 'modes': passe_modes}[p](inst)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        inst.retirer()
        subprocess.run(['rm', '-rf', inst.dossier])
        print('installation d\'essai (serveurs, écrans, fichier des versions, volume, base) retirée', flush=True)
    print(f'setup-admin : {ok} OK, {ko} en échec')
    return 1 if ko else 0


if len(sys.argv) < 4:
    sys.exit('usage : setup-admin.py <base> <mot de passe admin> <projet> [api|ecran|modes]…')
sys.exit(hote(*sys.argv[1:4]))
