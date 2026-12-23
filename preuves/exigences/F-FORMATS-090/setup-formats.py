"""X-014, D-032 : le setup initial d'une installation neuve, partie FORMATS (F-FORMATS-036, F-FORMATS-088 à 090 ;
RG-FORMATS-148, 149, 151 à 154 ; RG-ADMIN-101). Joué comme les scénarios de Q-TRAITEMENTS-007 (fichier
<preuves>/<F-…>/scenario).

Le setup ne se passe qu'une fois par base : la pile qui rejoue les preuves l'a déjà fini. Ce scénario monte donc, à côté
d'elle et sans la toucher, une installation neuve d'essai (même montage que exigences/X-014/setup-securite.py de la
vérification SECURITE, noms distincts pour que les deux puissent coexister) : un serveur (image du serveur de la pile,
réseau interne de la pile, base vide hangar_x014f dans le PostgreSQL de la pile, volume vide, sans fichier de clés) et un
jeu d'écrans (image des écrans de la pile, /api/ relayé à ce serveur par /etc/nginx/hangar.d/, port publié sur 127.0.0.1).
Chaque passe sur une base et un volume neufs :

1. « api » (F-FORMATS-089, F-FORMATS-036) : avant le setup, /formats refusé (503) ; jeton faux refusé, juste accepté ;
   étape « Formats » : brouillon tout coché, refus (formats absent, un format sans valeur, aucun format), apt et docker
   coupés ; dépôts par défaut demandés ; aucune donnée avant la fin ; fin ; puis : jeton refusé (409), plus aucun compte
   par défaut, état des formats lu par /formats, quatre dépôts maven créés à la fin du setup sur le stockage default,
   format coupé absent des listes (recettes, critères de nettoyage, choix de formats, types de tâche, envois), 400
   format.disabled à la création d'un dépôt, d'une politique, d'un privilège, d'une tâche et au filtre de la recherche,
   409 format.in-use pour maven2, apt rallumé puis recoupé ;
2. « sans-maven » (F-FORMATS-090, RG-ADMIN-101) : raw seul ; l'étape « Default repositories » disparaît des étapes ; fin ;
   aucun dépôt, raw seul activé, dernier format non coupable (400 setup.formats.none), /repository/maven-public en 404,
   plus aucun compte par défaut ;
3. « ecran » (F-FORMATS-090, F-FORMATS-088) : l'assistant à l'écran (Playwright, assistant-formats.ecran.ts, conteneur
   Playwright de [rejouer-preuves]) : jeton, étape « Formats » (texte, sept cases cochées, refus sans format, maven2
   décoché retire « Default repositories »), Maven 2 et Raw seuls, dépôts par défaut, récapitulatif, fin, connexion de
   l'administrateur créé, écran Administration > Repository > Formats (Helm allumé) ; puis, par l'API : admin refusé,
   seuls l'administrateur créé et anonymous, formats maven2, raw, helm activés.

python3 setup-formats.py <base> <mot de passe admin> <projet> [api|sans-maven|ecran]…, depuis l'hôte, dans le dépôt
hangar-deploiement de la pile. Mots de passe et jeton jamais affichés ni dans une ligne de commande (fichiers
d'environnement temporaires 600). Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import http.cookiejar, json, os, pathlib, secrets, socket, subprocess, sys, tempfile, time, urllib.error, urllib.request

ICI = pathlib.Path(__file__).resolve().parent
PREUVES = ICI.parents[1]
IMG_PLAYWRIGHT = 'mcr.microsoft.com/playwright:v1.66.1-noble'
BASE_DB = 'hangar_x014f'
ALIAS = 'x014f-serveur'
FORMATS = ['maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm']
LIBELLES = ['Maven 2 (mvn, Gradle)', 'APT (Debian, Ubuntu)', 'Raw (any file, curl)',
            'Docker (docker, OCI images, Helm OCI charts)', 'npm', 'PyPI (pip, twine)', 'Helm (chart repositories)']
MAVEN = ['maven-central', 'maven-public', 'maven-releases', 'maven-snapshots']
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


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
    """Un navigateur minimal : cookies (session de setup, session de Hangar, XSRF-TOKEN), JSON."""

    def __init__(self, base):
        self.base = base
        self.pot = http.cookiejar.CookieJar()
        self.ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.pot))

    def appel(self, methode, chemin, corps=None):
        entetes = {'Accept': 'application/json'}
        if corps is not None:
            entetes['Content-Type'] = 'application/json'
        xsrf = next((c.value for c in self.pot if c.name == 'XSRF-TOKEN'), None)
        if xsrf and methode != 'GET':
            entetes['X-XSRF-TOKEN'] = xsrf
        r = urllib.request.Request(self.base + '/api/v1' + chemin, method=methode, headers=entetes,
                                   data=None if corps is None else json.dumps(corps).encode())
        try:
            with self.ouvreur.open(r, timeout=120) as rep:
                brut, code = rep.read(), rep.status
        except urllib.error.HTTPError as e:
            brut, code = e.read(), e.code
        try:
            return code, (json.loads(brut) if brut else {})
        except ValueError:
            return code, {}


def erreurs(rep):
    return [(e.get('field'), e.get('code'), e.get('message')) for e in (rep or {}).get('errors') or []]


def refus(rep):
    """(code, detail) d'un problème rendu."""
    return (rep or {}).get('code'), (rep or {}).get('detail')


class Installation:
    """Un serveur neuf et ses écrans, à côté de la pile."""

    def __init__(self, projet):
        self.projet = projet
        modele = f'{projet}-backend-1-1'
        self.image = sh('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
        self.image_ecrans = sh('docker', 'inspect', '-f', '{{.Config.Image}}', f'{projet}-frontend-1-1', sortie=True).strip()
        if not self.image or not self.image_ecrans:
            raise RuntimeError(f'pile {projet} introuvable (conteneurs {modele}, {projet}-frontend-1-1)')
        env = [l for l in sh('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele, sortie=True).splitlines() if l]
        retires = ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG', 'LANGUAGE', 'LC_ALL', 'JAVA_VERSION',
                   'HANGAR_DB_URL', 'HANGAR_SETUP_TOKEN', 'HANGAR_ADMIN_PASSWORD', 'HANGAR_SECURITY_RANDOM_PASSWORD',
                   'HANGAR_PASSWORD_POLICY', 'HANGAR_PASSWORD_POLICY_MESSAGE', 'HANGAR_SKIP_DEFAULT_REPOSITORIES')
        self.env = [l for l in env if l.split('=', 1)[0] not in retires]
        self.db_user = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
        self.pg = f'{projet}-postgres-1'
        self.rep = f'{projet}-repartiteur-1'
        self.serveur = f'{projet}-x014f-serveur'
        self.ecrans = f'{projet}-x014f-ecrans'
        self.volume = f'{projet}_x014f'
        self.port = port_libre()
        self.base = f'http://127.0.0.1:{self.port}'
        self.jeton = secrets.token_urlsafe(32)
        self.dossier = tempfile.mkdtemp(prefix='x014f-')

    def psql(self, sql, base='postgres', sortie=False):
        return sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', base, '-c', sql, sortie=sortie)

    def requete(self, sql):
        return self.psql(sql, BASE_DB, sortie=True).split()

    def retirer(self):
        for n in (self.ecrans, self.serveur):
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', self.volume)
        self.psql(f'drop database if exists {BASE_DB} with (force)')

    def demarrer(self):
        self.retirer()
        if self.psql(f'create database {BASE_DB}'):
            raise RuntimeError('base d\'essai non créée')
        sh('docker', 'volume', 'create', self.volume, check=True)
        fichier = os.path.join(self.dossier, 'serveur.env')
        with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
            f.write('\n'.join(self.env + [f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_DB}', 'HANGAR_NOEUD=x014f',
                                          f'HANGAR_SETUP_TOKEN={self.jeton}']) + '\n')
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
        conf = os.path.join(self.dossier, 'x014f.conf')
        with open(conf, 'w', encoding='utf-8') as f:
            f.write('location /api/ {\n  proxy_pass http://%s:8080;\n  proxy_http_version 1.1;\n'
                    '  proxy_set_header Host $http_host;\n  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n'
                    '  proxy_set_header X-Forwarded-Proto $scheme;\n  proxy_set_header X-Forwarded-Host $http_host;\n'
                    '  proxy_set_header Connection "";\n  proxy_pass_header Server;\n}\n' % ALIAS)
        os.chmod(conf, 0o644)
        os.chmod(self.dossier, 0o755)
        sh('docker', 'create', '--name', self.ecrans, '--network', f'{self.projet}_interne', '-p', f'127.0.0.1:{self.port}:80',
           '-v', f'{conf}:/etc/nginx/hangar.d/x014f.conf:ro', self.image_ecrans, check=True)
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

    def code_repository(self, chemin):
        """Code HTTP de /repository/<chemin> servi par le serveur d'essai (lu depuis le répartiteur de la pile)."""
        return sh('docker', 'exec', self.rep, 'curl', '-s', '-o', '/dev/null', '-w', '%{http_code}',
                  f'http://{ALIAS}:8080/repository/{chemin}', sortie=True).strip()

    def utilisateurs_en_base(self):
        return sorted(self.requete('select id from utilisateur'))

    def depots_en_base(self):
        return sorted(self.requete('select nom from depot'))


def ouvrir(inst):
    c = Client(inst.base)
    code, rep = c.appel('GET', '/setup')
    verif('installation neuve : setup requis, pas de session', (code, rep.get('required'), rep.get('session')), (200, True, False))
    code, rep = c.appel('GET', '/formats')
    verif('avant le setup, /formats refusé comme tout le reste (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    verif('installation neuve : aucun dépôt en base avant le setup (plus rien au démarrage, RG-FORMATS-154)', inst.depots_en_base(), [])
    code, rep = c.appel('POST', '/setup/session', {'token': inst.jeton[:-1] + ('A' if inst.jeton[-1] != 'A' else 'B')})
    verif('jeton faux : 401 setup.token.invalid', (code, rep.get('code')), (401, 'setup.token.invalid'))
    code, etat = c.appel('POST', '/setup/session', {'token': inst.jeton})
    verif('jeton juste : session de setup ouverte', code, 200)
    return c, etat


def ids(etat):
    return [e['id'] for e in etat.get('steps') or []]


def etapes_communes(c, inst, etat, admin):
    """Les étapes des autres modules, avec des choix sûrs ; l'étape Formats et les dépôts par défaut sont faits à part."""
    code, _ = c.appel('PUT', '/setup/steps/public-address', {'publicAddress': inst.base})
    verif('public-address enregistrée', code, 200)
    code, _ = c.appel('GET', '/setup/steps/encryption-key')
    code2, _ = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('encryption-key : clé créée par Hangar, confirmée', (code, code2), (200, 200))
    code, _ = c.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('storage : dossier partagé', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/sign-in-sources', {'ldap': None, 'saml': None, 'oidc': None})
    verif('sign-in-sources : comptes locaux seuls', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/passwords-and-sessions', {
        'minimumLength': 12, 'requireUpperCase': False, 'requireLowerCase': False, 'requireDigit': False,
        'requireOther': False, 'sessionTimeoutMinutes': 30})
    verif('passwords-and-sessions : 12 caractères, 30 minutes', code, 200)
    code, rep = c.appel('PUT', '/setup/steps/administrator-account', admin)
    verif(f'administrator-account : {admin["userId"]}', (code, erreurs(rep)), (200, []))
    code, _ = c.appel('PUT', '/setup/steps/guest-access', {'enabled': False})
    verif('guest-access : connexion exigée', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('email : plus tard', code, 200)
    if 'updates' in ids(etat):
        code, _ = c.appel('PUT', '/setup/steps/updates', {'enabled': False, 'url': None})
        verif('updates : coupé', code, 200)
    inconnues = [i for i in ids(etat) if i not in ('public-address', 'encryption-key', 'formats', 'storage', 'default-repositories',
                                                   'sign-in-sources', 'passwords-and-sessions', 'administrator-account',
                                                   'guest-access', 'email', 'updates', 'review')]
    verif('aucune autre étape (installation compose : pas d\'étape de certificat, D-031)', inconnues, [])


def compte(nom):
    return {'userId': nom, 'firstName': 'Essai', 'lastName': 'Formats', 'email': f'{nom}@example.org',
            'password': 'X014f-' + secrets.token_hex(6) + '-a7'}


def apres_fin(inst, c, admin):
    code, rep = c.appel('POST', '/setup/finish')
    verif('fin du setup', (code, rep.get('code'), rep.get('step')), (200, None, None))
    if code != 200:
        raise RuntimeError(f'fin du setup refusée : {rep.get("code")} {rep.get("step")} {rep.get("detail")}')
    code, rep = Client(inst.base).appel('GET', '/setup')
    verif('après la fin : setup plus requis', (code, rep.get('required')), (200, False))
    code, rep = Client(inst.base).appel('POST', '/setup/session', {'token': inst.jeton})
    verif('après la fin : le jeton ne rouvre rien (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    for nom, secret in (('admin', inst.ancien), ('admin', admin['password']), ('administrator', inst.ancien)):
        code, _ = Client(inst.base).appel('POST', '/session', {'username': nom, 'password': secret})
        verif(f'plus aucun compte par défaut : « {nom} » ne se connecte pas', code, 401)
    verif('en base : seuls l\'administrateur nominatif et anonymous', inst.utilisateurs_en_base(), sorted(['anonymous', admin['userId']]))
    a = Client(inst.base)
    code, rep = a.appel('POST', '/session', {'username': admin['userId'], 'password': admin['password']})
    verif('l\'administrateur créé se connecte', (code, rep.get('authenticated')), (200, True))
    return a


def etats(a):
    code, rep = a.appel('GET', '/formats')
    items = rep.get('items') or []
    return code, {i.get('format'): i.get('enabled') for i in items}, {i.get('format'): i.get('repositories') for i in items}, items


def hosted(nom, fmt):
    d = {'name': nom, 'format': fmt, 'kind': 'hosted', 'online': True, 'storage': {'name': 'default', 'checkContentType': False},
         'hosted': {'uploadPolicy': 'ALLOW'}}
    if fmt == 'raw':
        d['raw'] = {'contentDisposition': 'ATTACHMENT'}
    return d


def passe_api(inst):
    c, etat = ouvrir(inst)
    liste = ids(etat)
    verif('étapes : formats avant storage, storage avant default-repositories (RG-ADMIN-101)',
          [i for i in liste if i in ('formats', 'storage', 'default-repositories')], ['formats', 'storage', 'default-repositories'])
    code, etat = c.appel('GET', '/setup')
    verif('F-FORMATS-090 : brouillon de l\'étape Formats : les sept formats, tous cochés',
          ((etat.get('draft') or {}).get('formats') or {}).get('formats'), {f: True for f in FORMATS})

    # F-FORMATS-090, RG-FORMATS-153 : refus de l'étape.
    code, rep = c.appel('PUT', '/setup/steps/formats', {'formats': None})
    verif('formats absent : 400, champ formats', (code, [e[:2] for e in erreurs(rep)]), (400, [('formats', 'value.required')]))
    tous = {f: True for f in FORMATS}
    code, rep = c.appel('PUT', '/setup/steps/formats', {'formats': dict(tous, apt=None)})
    verif('un format sans valeur : 400, champ formats.apt', (code, [e[:2] for e in erreurs(rep)]), (400, [('formats.apt', 'value.required')]))
    code, rep = c.appel('PUT', '/setup/steps/formats', {'formats': {f: False for f in FORMATS}})
    verif('aucun format : 400 « Turn on at least one format. »', (code, erreurs(rep)),
          (400, [('formats', 'setup.formats.none', 'Turn on at least one format.')]))
    choix = dict(tous, apt=False, docker=False)
    code, etat = c.appel('PUT', '/setup/steps/formats', {'formats': choix})
    verif('apt et docker coupés : étape enregistrée', code, 200)
    verif('brouillon : le choix est gardé', ((etat.get('draft') or {}).get('formats') or {}).get('formats'), choix)
    verif('maven2 coché : l\'étape default-repositories reste', 'default-repositories' in ids(etat), True)

    admin = compte('x014f.admin')
    etapes_communes(c, inst, etat, admin)
    # Après Storage (RG-ADMIN-102 : un changement de Formats ou de Storage fait revoir Default repositories).
    code, rep = c.appel('PUT', '/setup/steps/default-repositories', {'create': True})
    verif('default-repositories : création demandée', code, 200)
    verif('rien n\'est appliqué avant la fin : aucun dépôt en base', inst.depots_en_base(), [])
    a = apres_fin(inst, c, admin)

    # F-FORMATS-088 : l'état fixé par le setup, lu par /formats.
    code, actifs, nombres, items = etats(a)
    verif('F-FORMATS-088 : /formats rend les sept formats dans l\'ordre, avec leur ligne d\'aide',
          (code, [i.get('format') for i in items], [i.get('label') for i in items]), (200, FORMATS, LIBELLES))
    verif('F-FORMATS-088 : état enregistré par la fin du setup (apt et docker coupés)', actifs, {f: f not in ('apt', 'docker') for f in FORMATS})

    # F-FORMATS-036, RG-FORMATS-154 : quatre dépôts maven créés par la fin du setup.
    verif('F-FORMATS-036 : quatre dépôts maven créés à la fin du setup', (inst.depots_en_base(), nombres.get('maven2')), (MAVEN, 4))
    code, r = a.appel('GET', '/repositories/maven-releases')
    verif('F-FORMATS-036 : maven-releases hosted RELEASE sur default',
          (code, r.get('kind'), (r.get('maven') or {}).get('versionPolicy'), (r.get('storage') or {}).get('name')),
          (200, 'hosted', 'RELEASE', 'default'))
    code, r = a.appel('GET', '/repositories/maven-snapshots')
    verif('F-FORMATS-036 : maven-snapshots SNAPSHOT', (code, (r.get('maven') or {}).get('versionPolicy')), (200, 'SNAPSHOT'))
    code, r = a.appel('GET', '/repositories/maven-central')
    verif('F-FORMATS-036 : maven-central proxy de Maven Central',
          (code, r.get('kind'), 'repo1.maven.org' in str((r.get('proxy') or {}).get('remoteUrl'))), (200, 'proxy', True))
    code, r = a.appel('GET', '/repositories/maven-public')
    verif('F-FORMATS-036 : maven-public groupe des trois',
          (code, r.get('kind'), sorted((r.get('group') or {}).get('memberNames') or [])),
          (200, 'group', ['maven-central', 'maven-releases', 'maven-snapshots']))

    # F-FORMATS-089, RG-FORMATS-151 : format coupé absent des listes.
    code, r = a.appel('GET', '/repository-recipes')
    fr = {i.get('format') for i in r.get('items') or []}
    verif('recettes : ni apt ni docker, maven2 et raw présents', (code, fr & {'apt', 'docker'}, {'maven2', 'raw'} <= fr), (200, set(), True))
    code, r = a.appel('GET', '/cleanup-criteria')
    fr = {i.get('format') for i in r.get('items') or []}
    verif('critères de nettoyage : ni apt ni docker', (code, fr & {'apt', 'docker'}, 'raw' in fr), (200, set(), True))
    code, r = a.appel('GET', '/choices/repository-formats')
    verif('choix de formats : ni apt ni docker', (code, [i.get('id') for i in r] if isinstance(r, list) else r),
          (200, ['*', 'maven2', 'raw', 'npm', 'pypi', 'helm']))
    code, r = a.appel('GET', '/task-kinds?size=100')
    kinds = [i.get('id') for i in r.get('items') or []]
    verif('types de tâche : aucun apt.* ni docker.*, maven.* présents',
          (code, [k for k in kinds if k.startswith(('apt.', 'docker.'))], any(k.startswith('maven.') for k in kinds)), (200, [], True))
    code, r = a.appel('GET', '/upload/definitions')
    fr = {i.get('format') for i in r.get('items') or []}
    verif('définitions d\'envoi : ni apt ni docker', (code, fr & {'apt', 'docker'}, 'raw' in fr), (200, set(), True))

    # F-FORMATS-089, RG-FORMATS-149, RG-FORMATS-151 : 400 format.disabled.
    for fmt in ('apt', 'docker'):
        code, rep = a.appel('POST', '/repositories', hosted(f'x014f-{fmt}', fmt))
        verif(f'créer un dépôt {fmt} : 400 format.disabled', (code, refus(rep)),
              (400, ('format.disabled', f'The {fmt} format is turned off. Turn it on first.')))
    detail = ('format.disabled', 'The apt format is turned off. Turn it on first.')
    code, rep = a.appel('POST', '/cleanup-policies', {'name': 'x014f-apt', 'format': 'apt', 'criteria': {'publishedMoreThanDays': 30}})
    verif('politique de nettoyage apt : 400 format.disabled', (code, refus(rep)), (400, detail))
    code, rep = a.appel('POST', '/security/privileges', {'name': 'x014f-apt', 'type': 'repository-view',
                                                         'properties': {'format': 'apt', 'repository': '*', 'actions': ['read']}})
    verif('privilège repository-view apt : 400 format.disabled', (code, refus(rep)), (400, detail))
    code, rep = a.appel('POST', '/tasks', {'kind': 'apt.rebuild-metadata', 'name': 'x014f-apt', 'enabled': True, 'notifyOn': 'failure',
                                           'properties': {'repositoryName': '*'}, 'frequency': {'kind': 'on-demand'}})
    verif('tâche apt.rebuild-metadata : 400 format.disabled', (code, refus(rep)), (400, detail))
    code, rep = a.appel('GET', '/ui/search/components?q=x&format=apt')
    verif('filtre de recherche apt : 400 format.disabled', (code, refus(rep)), (400, detail))
    code, rep = a.appel('GET', '/ui/search/components?q=x&format=raw')
    verif('filtre de recherche raw (activé) : 200', code, 200)
    code, rep = a.appel('POST', '/repositories', hosted('x014f-raw', 'raw'))
    verif('créer un dépôt raw (activé) : 201', code, 201)
    verif('aucun point d\'accès : /repository/x014f-docker/ répond comme un dépôt inconnu (404)',
          (inst.code_repository('x014f-docker/'), inst.code_repository('x014f-aucun-depot/')), ('404', '404'))

    # F-FORMATS-088, RG-FORMATS-149 : bascules après le setup.
    code, rep = a.appel('PUT', '/formats/maven2', {'enabled': False})
    verif('couper maven2 qui a quatre dépôts : 409 format.in-use', (code, refus(rep)),
          (409, ('format.in-use', 'The maven2 format still has repositories: ' + ', '.join(MAVEN) + '. Delete them first.')))
    code, rep = a.appel('PUT', '/formats/apt', {'enabled': True})
    verif('apt rallumé : 200', (code, rep.get('enabled'), rep.get('repositories')), (200, True, 0))
    code, r = a.appel('GET', '/repository-recipes')
    verif('apt rallumé : de retour dans les recettes', 'apt' in {i.get('format') for i in r.get('items') or []}, True)
    code, rep = a.appel('PUT', '/formats/apt', {'enabled': False})
    verif('apt recoupé (aucun dépôt) : 200', (code, rep.get('enabled')), (200, False))
    code, actifs, _, _ = etats(a)
    verif('état final : apt et docker coupés', actifs, {f: f not in ('apt', 'docker') for f in FORMATS})


def passe_sans_maven(inst):
    c, etat = ouvrir(inst)
    verif('default-repositories offerte tant que maven2 est coché', 'default-repositories' in ids(etat), True)
    code, rep = c.appel('PUT', '/setup/steps/default-repositories', {'create': True})
    verif('default-repositories : création demandée (avant de décocher maven2)', code, 200)
    code, etat = c.appel('PUT', '/setup/steps/formats', {'formats': {f: f == 'raw' for f in FORMATS}})
    verif('F-FORMATS-090 : raw seul : étape enregistrée', code, 200)
    verif('RG-ADMIN-101, RG-FORMATS-153 : maven2 décoché retire l\'étape default-repositories', 'default-repositories' in ids(etat), False)
    admin = compte('x014f.raw')
    etapes_communes(c, inst, etat, admin)
    code, etat = c.appel('GET', '/setup')
    verif('toujours pas d\'étape default-repositories', 'default-repositories' in ids(etat), False)
    a = apres_fin(inst, c, admin)
    code, actifs, nombres, _ = etats(a)
    verif('F-FORMATS-090 : raw seul activé à la fin du setup', (code, actifs), (200, {f: f == 'raw' for f in FORMATS}))
    verif('aucun dépôt (dépôts par défaut demandés, mais maven2 coupé)', (inst.depots_en_base(), sum(nombres.values())), ([], 0))
    code, rep = a.appel('PUT', '/formats/raw', {'enabled': False})
    verif('dernier format : 400 setup.formats.none', (code, erreurs(rep)), (400, [('enabled', 'setup.formats.none', 'Turn on at least one format.')]))
    verif('/repository/maven-public/ : 404 (aucun dépôt par défaut)', inst.code_repository('maven-public/'), '404')
    code, rep = a.appel('POST', '/repositories', hosted('x014f-maven', 'maven2'))
    verif('créer un dépôt maven2 : 400 format.disabled', (code, refus(rep)),
          (400, ('format.disabled', 'The maven2 format is turned off. Turn it on first.')))
    code, rep = a.appel('PUT', '/formats/maven2', {'enabled': True})
    verif('maven2 allumé après le setup : 200', (code, rep.get('enabled')), (200, True))


def passe_ecran(inst):
    mdp = 'X014f-' + secrets.token_hex(6) + '-a7'
    fichier = os.path.join(inst.dossier, 'ecran.env')
    with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write(f'BASE_URL={inst.base}\nHANGAR_X014F_JETON={inst.jeton}\nHANGAR_X014F_MDP={mdp}\n')
    rapport = tempfile.mkdtemp(prefix='x014f-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/x014f.json npx playwright test --config exigences/F-FORMATS-090/playwright.config.ts '
              '--workers=1 --reporter=line,json')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', fichier, '-v', f'{PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(fichier)
    try:
        donnees = json.load(open(os.path.join(rapport, 'x014f.json'), encoding='utf-8'))
        stats = donnees.get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    verif('assistant à l\'écran (assistant-formats.ecran.ts) : toutes les étapes vertes', resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])
    for nom in ('admin', 'administrator'):
        code, _ = Client(inst.base).appel('POST', '/session', {'username': nom, 'password': inst.ancien})
        verif(f'après le setup à l\'écran : « {nom} » ne se connecte pas', code, 401)
    verif('après le setup à l\'écran : seuls l\'administrateur créé et anonymous', inst.utilisateurs_en_base(), ['anonymous', 'x014f.ecran'])
    a = Client(inst.base)
    code, _ = a.appel('POST', '/session', {'username': 'x014f.ecran', 'password': mdp})
    verif('l\'administrateur créé à l\'écran se connecte', code, 200)
    code, actifs, nombres, _ = etats(a)
    verif('formats choisis à l\'écran (Maven 2, Raw), puis Helm allumé par l\'écran Formats',
          (code, actifs), (200, {f: f in ('maven2', 'raw', 'helm') for f in FORMATS}))
    verif('dépôts par défaut créés (case cochée par défaut à l\'écran)', (inst.depots_en_base(), nombres.get('maven2')), (MAVEN, 4))


def hote(_base, mdp, projet):
    passes = sys.argv[4:] or ['api', 'sans-maven', 'ecran']
    inst = Installation(projet)
    # Mot de passe essayé sur « admin » : celui de l'ancien compte admin de la pile (HANGAR_ADMIN_PASSWORD), sinon tiré au
    # hasard ; jamais une valeur par défaut de l'origine (BRIEF § 5).
    inst.ancien = mdp or secrets.token_urlsafe(12)
    try:
        for p in passes:
            print(f'--- passe {p} : installation neuve sur {inst.base}', flush=True)
            inst.demarrer()
            {'api': passe_api, 'sans-maven': passe_sans_maven, 'ecran': passe_ecran}[p](inst)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        inst.retirer()
        subprocess.run(['rm', '-rf', inst.dossier])
        print('installation d\'essai (serveur, écrans, volume, base) retirée', flush=True)
    print(f'setup-formats : {ok} OK, {ko} en échec')
    return 1 if ko else 0


if len(sys.argv) < 4:
    sys.exit('usage : setup-formats.py <base> <mot de passe admin> <projet> [api|sans-maven|ecran]…')
sys.exit(hote(*sys.argv[1:4]))
