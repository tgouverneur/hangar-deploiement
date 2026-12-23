"""X-014, D-032 : le setup initial d'une installation neuve, partie DEPOTS (F-DEPOTS-150, F-DEPOTS-151 ; RG-DEPOTS-131,
RG-DEPOTS-132, RG-DEPOTS-046 ; cas de recette C54, C55, C56 de modules/depots/spec.md). Joué comme les scénarios de
Q-TRAITEMENTS-007 (fichier <preuves>/F-DEPOTS-151/scenario).

Le setup ne se passe qu'une fois par base, et la pile qui rejoue les preuves l'a déjà fini : ce scénario monte donc, à côté
d'elle et sans la toucher, une installation neuve d'essai, refaite pour chaque passe : un serveur (image du serveur de la
pile, sur son réseau interne, base vide hangar_x014_depots dans le PostgreSQL de la pile, volume de données vide) et un jeu
d'écrans (image des écrans de la pile, /api/ relayé à ce serveur par /etc/nginx/hangar.d/, port publié sur 127.0.0.1).
Le serveur d'essai reçoit aussi HANGAR_REPOSITORIES_SKIP_DEFAULTS=true et HANGAR_SKIP_DEFAULT_REPOSITORIES=true, qui ne
doivent plus rien changer (C56, E-DEPOTS-014).

Passes (toutes par défaut, ou celles nommées après les trois arguments) :
1. « coche » : avant le setup, aucun dépôt et tout est refusé (503 setup.required) ; jeton faux refusé, juste accepté ;
   chaque étape ; « Default repositories » après « Storage », cochée par défaut, refus d'un choix absent ; fin ; puis jeton
   refusé (409 setup.finished), plus aucun compte par défaut, les quatre dépôts avec les réglages de RG-DEPOTS-046 sur le
   stockage default, une seule fois ; serveur redémarré : toujours quatre (rien n'est créé au démarrage) (C54, C56) ;
2. « decoche » : case décochée → aucun dépôt après la fin ; le stockage default existe (C55) ;
3. « sans-maven » : maven2 coupé à l'étape « Formats » → l'étape n'est plus offerte (liste, brouillon nul), son
   enregistrement répond 409 setup.step.not-applicable ; maven2 rallumé → elle revient, cochée ; recoupé → fin sans dépôt ;
4. « ecran » : l'assistant à l'écran (Playwright, exigences/X-014/depots-setup.ecran.ts, conteneur Playwright de
   [rejouer-preuves]) : jeton, chaque étape, l'étape « Default repositories » (textes, case cochée), récapitulatif, fin,
   connexion de l'administrateur créé, les quatre dépôts dans l'écran des dépôts ; puis, par l'API : admin refusé.

python3 setup-depots.py <base> <mot de passe admin de la pile> <projet> [passe…], depuis l'hôte, dans le dépôt
hangar-deploiement de la pile. Jeton et mots de passe passés par fichiers temporaires (600), jamais affichés ni dans une
ligne de commande. Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import http.cookiejar, json, os, pathlib, secrets, socket, subprocess, sys, tempfile, time, urllib.error, urllib.request

ICI = pathlib.Path(__file__).resolve().parent
PREUVES = ICI.parents[1]
IMG_PLAYWRIGHT = 'mcr.microsoft.com/playwright:v1.66.1-noble'
BASE_DB = 'hangar_x014_depots'
ALIAS = 'x014-depots-serveur'
DEPOTS = ['maven-central', 'maven-public', 'maven-releases', 'maven-snapshots']
PASSES = ['coche', 'decoche', 'sans-maven', 'ecran']
nb_ok = nb_ko = 0


def verif(libelle, obtenu, attendu):
    global nb_ok, nb_ko
    if obtenu == attendu:
        nb_ok += 1
        print(f'OK    {libelle} ({obtenu})', flush=True)
    else:
        nb_ko += 1
        print(f'ECHEC {libelle} : obtenu {obtenu}, attendu {attendu}', flush=True)


def lancer(*args, check=False, sortie=False):
    r = subprocess.run(list(args), stdout=subprocess.PIPE if sortie else subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
    if check and r.returncode:
        raise RuntimeError(f'commande en échec : {" ".join(args[:3])}')
    return r.stdout if sortie else r.returncode


def port_libre():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        return s.getsockname()[1]


def fichier_secret(dossier, nom, lignes):
    chemin = os.path.join(dossier, nom)
    with open(os.open(chemin, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lignes) + '\n')
    return chemin


class Api:
    """Cookies (session de setup, session Hangar, XSRF-TOKEN) et JSON."""

    def __init__(self, base):
        self.base = base
        self.pot = http.cookiejar.CookieJar()
        self.ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.pot))

    def __call__(self, methode, chemin, corps=None):
        entetes = {'Accept': 'application/json'}
        if corps is not None:
            entetes['Content-Type'] = 'application/json'
        xsrf = next((c.value for c in self.pot if c.name == 'XSRF-TOKEN'), None)
        if xsrf and methode != 'GET':
            entetes['X-XSRF-TOKEN'] = xsrf
        req = urllib.request.Request(self.base + '/api/v1' + chemin, method=methode, headers=entetes,
                                     data=None if corps is None else json.dumps(corps).encode())
        try:
            with self.ouvreur.open(req, timeout=120) as rep:
                brut, code = rep.read(), rep.status
        except urllib.error.HTTPError as e:
            brut, code = e.read(), e.code
        try:
            return code, (json.loads(brut) if brut else {})
        except ValueError:
            return code, {}


def champs(rep):
    return [(e.get('field'), e.get('code')) for e in (rep or {}).get('errors') or []]


class Essai:
    """Une installation neuve (serveur et écrans) à côté de la pile, sur sa base et son volume."""

    def __init__(self, projet):
        self.projet = projet
        modele = f'{projet}-backend-1-1'
        self.image = lancer('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
        self.image_ecrans = lancer('docker', 'inspect', '-f', '{{.Config.Image}}', f'{projet}-frontend-1-1', sortie=True).strip()
        if not self.image or not self.image_ecrans:
            raise RuntimeError(f'pile {projet} introuvable (serveur ou écrans)')
        env = [l for l in lancer('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele,
                                 sortie=True).splitlines() if l]
        ecartes = ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG', 'LANGUAGE', 'LC_ALL', 'JAVA_VERSION',
                   'HANGAR_DB_URL', 'HANGAR_SETUP_TOKEN', 'HANGAR_ADMIN_PASSWORD', 'HANGAR_SECURITY_RANDOM_PASSWORD',
                   'HANGAR_REPOSITORIES_SKIP_DEFAULTS', 'HANGAR_SKIP_DEFAULT_REPOSITORIES')
        self.env = [l for l in env if l.split('=', 1)[0] not in ecartes]
        self.db_user = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
        self.pg = f'{projet}-postgres-1'
        self.rep = f'{projet}-repartiteur-1'
        self.serveur = f'{projet}-x014-depots-serveur'
        self.ecrans = f'{projet}-x014-depots-ecrans'
        self.volume = f'{projet}_x014_depots'
        self.port = port_libre()
        self.base = f'http://127.0.0.1:{self.port}'
        self.jeton = secrets.token_urlsafe(32)
        self.dossier = tempfile.mkdtemp(prefix='x014-depots-')

    def sql(self, requete, base='postgres', sortie=False):
        return lancer('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', base, '-c', requete, sortie=sortie)

    def lire(self, requete):
        return self.sql(requete, BASE_DB, sortie=True).split()

    def retirer(self):
        for n in (self.ecrans, self.serveur):
            lancer('docker', 'rm', '-f', n)
        lancer('docker', 'volume', 'rm', self.volume)
        self.sql(f'drop database if exists {BASE_DB} with (force)')

    def attendre_serveur(self):
        limite = time.time() + 420
        while time.time() < limite:
            if lancer('docker', 'exec', self.rep, 'curl', '-sf', f'http://{ALIAS}:8080/actuator/health') == 0:
                return
            time.sleep(5)
        raise RuntimeError('serveur d\'essai pas sain en 420 s')

    def demarrer(self):
        self.retirer()
        if self.sql(f'create database {BASE_DB}'):
            raise RuntimeError('base d\'essai non créée')
        lancer('docker', 'volume', 'create', self.volume, check=True)
        env = fichier_secret(self.dossier, 'serveur.env', self.env + [
            f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_DB}', 'HANGAR_NOEUD=x014d',
            f'HANGAR_SETUP_TOKEN={self.jeton}',
            # C56, E-DEPOTS-014 : posés, ils ne sont plus lus.
            'HANGAR_REPOSITORIES_SKIP_DEFAULTS=true', 'HANGAR_SKIP_DEFAULT_REPOSITORIES=true'])
        lancer('docker', 'run', '-d', '--name', self.serveur, '--network', f'{self.projet}_interne', '--network-alias', ALIAS,
               '-v', f'{self.volume}:/var/lib/hangar', '--env-file', env, self.image, check=True)
        os.unlink(env)
        self.attendre_serveur()
        conf = os.path.join(self.dossier, 'x014-depots.conf')
        with open(conf, 'w', encoding='utf-8') as f:
            f.write('location /api/ {\n  proxy_pass http://%s:8080;\n  proxy_http_version 1.1;\n'
                    '  proxy_set_header Host $http_host;\n  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n'
                    '  proxy_set_header X-Forwarded-Proto $scheme;\n  proxy_set_header X-Forwarded-Host $http_host;\n'
                    '  proxy_set_header Connection "";\n}\n' % ALIAS)
        os.chmod(conf, 0o644)
        os.chmod(self.dossier, 0o755)
        lancer('docker', 'create', '--name', self.ecrans, '--network', f'{self.projet}_interne',
               '-p', f'127.0.0.1:{self.port}:80', '-v', f'{conf}:/etc/nginx/hangar.d/x014-depots.conf:ro', self.image_ecrans,
               check=True)
        lancer('docker', 'network', 'connect', f'{self.projet}_expose', self.ecrans, check=True)
        lancer('docker', 'start', self.ecrans, check=True)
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

    def redemarrer_serveur(self):
        lancer('docker', 'restart', self.serveur, check=True)
        self.attendre_serveur()

    def depots_en_base(self):
        return sorted(self.lire('select nom from depot'))

    def utilisateurs_en_base(self):
        return sorted(self.lire('select id from utilisateur'))


def avant_setup(essai):
    api = Api(essai.base)
    code, rep = api('GET', '/setup')
    verif('installation neuve : setup requis, sans session', (code, rep.get('required'), rep.get('session')), (200, True, False))
    verif('F-DEPOTS-150 : rien n\'est créé au premier démarrage, même avec les anciens réglages à vrai (table depot vide)',
          essai.depots_en_base(), [])
    code, rep = api('GET', '/repositories')
    verif('avant le setup, la liste des dépôts est refusée (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    faux = 'x014-jeton-faux-' + secrets.token_urlsafe(24)
    code, rep = api('POST', '/setup/session', {'token': faux})
    verif('jeton faux : 401 setup.token.invalid', (code, rep.get('code')), (401, 'setup.token.invalid'))
    code, etat = api('POST', '/setup/session', {'token': essai.jeton})
    verif('jeton juste : session de setup ouverte', code, 200)
    return api, etat


def ids(etat):
    return [e.get('id') for e in etat.get('steps') or []]


def etapes_communes(api, etat, admin, mdp, formats=None, creer=True):
    """Chaque étape, avec les choix de la démonstration ; « Default repositories » : creer (None : non offerte)."""
    offertes = ids(etat)
    code, _ = api('PUT', '/setup/steps/public-address', {'publicAddress': api.base})
    verif('public-address enregistrée', code, 200)
    if 'https-certificate' in offertes:
        code, _ = api('PUT', '/setup/steps/https-certificate', {'mode': 'self-signed', 'certificate': None, 'privateKey': None})
        verif('https-certificate enregistrée', code, 200)
    code, _ = api('GET', '/setup/steps/encryption-key')
    verif('encryption-key lue', code, 200)
    code, _ = api('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('encryption-key confirmée', code, 200)
    formats = formats or {f: True for f in ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')}
    code, etat = api('PUT', '/setup/steps/formats', {'formats': formats})
    verif(f'formats enregistrés (maven2 {formats["maven2"]})', code, 200)
    code, _ = api('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('storage enregistré (dossier partagé)', code, 200)
    if creer is not None:
        code, _ = api('PUT', '/setup/steps/default-repositories', {'create': creer})
        verif(f'default-repositories enregistrée (create {creer})', code, 200)
    code, _ = api('PUT', '/setup/steps/sign-in-sources', {'ldap': None, 'saml': None, 'oidc': None})
    verif('sign-in-sources enregistrée (comptes locaux)', code, 200)
    code, _ = api('PUT', '/setup/steps/passwords-and-sessions', {
        'minimumLength': 12, 'requireUpperCase': False, 'requireLowerCase': False, 'requireDigit': True, 'requireOther': False,
        'sessionTimeoutMinutes': 30})
    verif('passwords-and-sessions enregistrée', code, 200)
    code, _ = api('PUT', '/setup/steps/administrator-account', {
        'userId': admin, 'firstName': 'Essai', 'lastName': 'Depots', 'email': f'{admin}@example.org', 'password': mdp})
    verif(f'administrator-account enregistrée ({admin})', code, 200)
    code, _ = api('PUT', '/setup/steps/guest-access', {'enabled': False})
    verif('guest-access enregistrée (refusé)', code, 200)
    code, _ = api('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('email enregistrée (plus tard)', code, 200)
    if 'updates' in offertes:
        code, _ = api('PUT', '/setup/steps/updates', {'enabled': False, 'url': None})
        verif('updates enregistrée (coupé)', code, 200)


def finir(essai, api, mdp_pile, admin, mdp):
    code, rep = api('POST', '/setup/finish')
    verif('fin du setup', code, 200)
    code, rep = api('GET', '/setup')
    verif('après la fin : setup plus requis', (code, rep.get('required')), (200, False))
    code, rep = Api(essai.base)('POST', '/setup/session', {'token': essai.jeton})
    verif('après la fin : le jeton ne rouvre rien (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    for nom, secret in (('admin', mdp_pile),):
        code, _ = Api(essai.base)('POST', '/session', {'username': nom, 'password': secret})
        verif(f'plus aucun compte par défaut : « {nom} » refusé', code, 401)
    verif('en base : seuls l\'administrateur nominatif et anonymous', essai.utilisateurs_en_base(), sorted(['anonymous', admin]))
    a = Api(essai.base)
    code, rep = a('POST', '/session', {'username': admin, 'password': mdp})
    verif('l\'administrateur créé se connecte', (code, rep.get('authenticated')), (200, True))
    return a


def liste_depots(a):
    code, rep = a('GET', '/repositories')
    return code, sorted(d.get('name') for d in rep.get('items') or [])


def quatre_depots(a, essai):
    """RG-DEPOTS-046 : les quatre dépôts et leurs réglages, sur default (C54)."""
    code, noms = liste_depots(a)
    verif('C54 : les quatre dépôts par défaut sont listés', (code, noms), (200, DEPOTS))
    code, r = a('GET', '/repositories/maven-releases')
    verif('maven-releases : maven2 hosted, Release, Strict, envoi unique (Disable redeploy), en ligne, sur default, Inline',
          (code, r.get('format'), r.get('kind'), r.get('online'), (r.get('storage') or {}).get('name'),
           (r.get('storage') or {}).get('checkContentType'), (r.get('hosted') or {}).get('uploadPolicy'), r.get('maven')),
          (200, 'maven2', 'hosted', True, 'default', False, 'ALLOW_ONCE',
           {'versionPolicy': 'RELEASE', 'layoutPolicy': 'STRICT', 'contentDisposition': 'INLINE'}))
    code, r = a('GET', '/repositories/maven-snapshots')
    verif('maven-snapshots : maven2 hosted, Snapshot, Strict, Allow redeploy, sur default',
          (code, r.get('kind'), (r.get('storage') or {}).get('name'), (r.get('hosted') or {}).get('uploadPolicy'),
           (r.get('maven') or {}).get('versionPolicy'), (r.get('maven') or {}).get('layoutPolicy')),
          (200, 'hosted', 'default', 'ALLOW', 'SNAPSHOT', 'STRICT'))
    code, r = a('GET', '/repositories/maven-central')
    p, n, h = r.get('proxy') or {}, r.get('negativeCache') or {}, r.get('httpClient') or {}
    verif('maven-central : proxy de Maven Central, Release, Permissive, âges -1 et 1440, cache des absences 1440, blocage auto',
          (code, r.get('kind'), (r.get('storage') or {}).get('name'), p.get('remoteUrl'), p.get('componentMaxAgeMinutes'),
           p.get('metadataMaxAgeMinutes'), n.get('enabled'), n.get('ttlMinutes'), h.get('blocked'), h.get('autoBlock'),
           (r.get('maven') or {}).get('versionPolicy'), (r.get('maven') or {}).get('layoutPolicy')),
          (200, 'proxy', 'default', 'https://repo1.maven.org/maven2/', -1, 1440, True, 1440, False, True, 'RELEASE', 'PERMISSIVE'))
    code, r = a('GET', '/repositories/maven-public')
    verif('maven-public : group Mixed, Permissive, membres releases, snapshots, central dans cet ordre, sur default',
          (code, r.get('kind'), (r.get('storage') or {}).get('name'), (r.get('group') or {}).get('memberNames'),
           (r.get('maven') or {}).get('versionPolicy'), (r.get('maven') or {}).get('layoutPolicy')),
          (200, 'group', 'default', ['maven-releases', 'maven-snapshots', 'maven-central'], 'MIXED', 'PERMISSIVE'))
    verif('une seule fois chacun (table depot)', essai.depots_en_base(), DEPOTS)
    code, rep = a('GET', '/storages')
    verif('le stockage default existe, en dossier partagé (créé avant par l\'étape « Storage »)',
          (code, [(s.get('name'), s.get('kind')) for s in rep.get('items') or []]), (200, [('default', 'file')]))


def passe_coche(essai, mdp_pile):
    api, etat = avant_setup(essai)
    offertes = ids(etat)
    verif('F-DEPOTS-151 : « Default repositories » offerte, après « Storage » et avant « Sign-in sources »',
          [i for i in offertes if i in ('storage', 'default-repositories', 'sign-in-sources')],
          ['storage', 'default-repositories', 'sign-in-sources'])
    titre = next((e.get('title') for e in etat.get('steps') or [] if e.get('id') == 'default-repositories'), None)
    verif('titre de l\'étape', titre, 'Default repositories')
    verif('RG-DEPOTS-131 : case cochée par défaut (brouillon)', ((etat.get('draft') or {}).get('defaultRepositories')), {'create': True})
    code, rep = api('PUT', '/setup/steps/default-repositories', {'create': None})
    verif('choix absent refusé : 400 sur le champ create', (code, champs(rep)), (400, [('create', 'value.required')]))
    admin, mdp = 'x014.depots', 'x014-' + secrets.token_hex(6) + '7'
    etapes_communes(api, etat, admin, mdp, creer=True)
    code, etat = api('GET', '/setup')
    verif('brouillon : la case cochée est gardée', (etat.get('draft') or {}).get('defaultRepositories'), {'create': True})
    verif('aucun dépôt avant la fin du setup', essai.depots_en_base(), [])
    a = finir(essai, api, mdp_pile, admin, mdp)
    quatre_depots(a, essai)
    journal = subprocess.run(['docker', 'logs', essai.serveur], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout
    verif('journal : création des dépôts par défaut annoncée une fois',
          journal.count('Default repositories created: maven-releases, maven-snapshots, maven-central, maven-public'), 1)
    essai.redemarrer_serveur()
    verif('C56 : serveur redémarré (anciens réglages à vrai) : toujours les quatre, aucun doublon', essai.depots_en_base(), DEPOTS)
    a = Api(essai.base)
    a('POST', '/session', {'username': admin, 'password': mdp})
    code, noms = liste_depots(a)
    verif('après redémarrage : les quatre dépôts sont servis', (code, noms), (200, DEPOTS))
    code, _ = a('GET', '/repositories/maven-public')
    verif('maven-public lisible après redémarrage', code, 200)


def passe_decoche(essai, mdp_pile):
    api, etat = avant_setup(essai)
    admin, mdp = 'x014.sans', 'x014-' + secrets.token_hex(6) + '7'
    etapes_communes(api, etat, admin, mdp, creer=False)
    code, etat = api('GET', '/setup')
    verif('brouillon : la case décochée est gardée', (etat.get('draft') or {}).get('defaultRepositories'), {'create': False})
    a = finir(essai, api, mdp_pile, admin, mdp)
    code, noms = liste_depots(a)
    verif('C55 : case décochée : aucun dépôt', (code, noms), (200, []))
    verif('C55 : table depot vide', essai.depots_en_base(), [])
    code, rep = a('GET', '/repositories/maven-releases')
    verif('maven-releases n\'existe pas (404)', code, 404)
    code, rep = a('GET', '/storages')
    verif('C55 : le stockage default existe quand même', (code, [s.get('name') for s in rep.get('items') or []]), (200, ['default']))


def passe_sans_maven(essai, mdp_pile):
    api, etat = avant_setup(essai)
    sans = {f: f != 'maven2' for f in ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')}
    code, etat = api('PUT', '/setup/steps/formats', {'formats': sans})
    verif('formats : maven2 coupé', code, 200)
    code, etat = api('GET', '/setup')
    verif('RG-DEPOTS-131 : maven2 coupé, l\'étape n\'est plus offerte', 'default-repositories' in ids(etat), False)
    verif('maven2 coupé : brouillon de l\'étape nul', 'defaultRepositories' in (etat.get('draft') or {})
          and (etat.get('draft') or {}).get('defaultRepositories'), None)
    code, rep = api('PUT', '/setup/steps/default-repositories', {'create': True})
    verif('maven2 coupé : enregistrer l\'étape → 409 setup.step.not-applicable', (code, rep.get('code')),
          (409, 'setup.step.not-applicable'))
    code, _ = api('PUT', '/setup/steps/formats', {'formats': {f: True for f in sans}})
    code, etat = api('GET', '/setup')
    verif('maven2 rallumé : l\'étape revient, cochée', ('default-repositories' in ids(etat),
          (etat.get('draft') or {}).get('defaultRepositories')), (True, {'create': True}))
    admin, mdp = 'x014.nomaven', 'x014-' + secrets.token_hex(6) + '7'
    etapes_communes(api, etat, admin, mdp, formats=sans, creer=None)
    code, etat = api('GET', '/setup')
    verif('récapitulatif : « Default repositories » absente', 'default-repositories' in ids(etat), False)
    a = finir(essai, api, mdp_pile, admin, mdp)
    code, noms = liste_depots(a)
    verif('maven2 coupé : aucun dépôt après la fin', (code, noms), (200, []))
    verif('maven2 coupé : table depot vide', essai.depots_en_base(), [])


def passe_ecran(essai, mdp_pile):
    api = Api(essai.base)
    code, rep = api('GET', '/setup')
    verif('installation neuve : setup requis', (code, rep.get('required')), (200, True))
    mdp = 'x014-' + secrets.token_hex(6) + '7'
    env = fichier_secret(essai.dossier, 'ecran.env', [f'BASE_URL={essai.base}', f'HANGAR_X014_JETON={essai.jeton}',
                                                      f'HANGAR_X014_MDP={mdp}', f'HANGAR_X014_ANCIEN={mdp_pile}'])
    rapport = tempfile.mkdtemp(prefix='x014-depots-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/x014.json npx playwright test --config exigences/X-014/playwright-depots.config.ts '
              '--workers=1 --reporter=line,json')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', env, '-v', f'{PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(env)
    try:
        with open(os.path.join(rapport, 'x014.json'), encoding='utf-8') as f:
            stats = json.load(f).get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    verif('assistant à l\'écran (depots-setup.depots.ts) : vert', resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])
    code, _ = Api(essai.base)('POST', '/session', {'username': 'admin', 'password': mdp_pile})
    verif('après le setup à l\'écran : « admin » refusé', code, 401)
    verif('après le setup à l\'écran : seuls l\'administrateur créé et anonymous', essai.utilisateurs_en_base(),
          ['anonymous', 'x014.ecran'])
    verif('après le setup à l\'écran : les quatre dépôts (case cochée par défaut)', essai.depots_en_base(), DEPOTS)


def principal(_base, mdp_pile, projet, *demandees):
    passes = list(demandees) or PASSES
    inconnues = [p for p in passes if p not in PASSES]
    if inconnues:
        sys.exit(f'passe inconnue : {inconnues} (connues : {PASSES})')
    essai = Essai(projet)
    try:
        for p in passes:
            print(f'--- passe {p} : installation neuve sur {essai.base}', flush=True)
            essai.jeton = secrets.token_urlsafe(32)
            essai.demarrer()
            {'coche': passe_coche, 'decoche': passe_decoche, 'sans-maven': passe_sans_maven, 'ecran': passe_ecran}[p](essai, mdp_pile)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        essai.retirer()
        subprocess.run(['rm', '-rf', essai.dossier])
        print('installation d\'essai (serveur, écrans, volume, base) retirée', flush=True)
    print(f'setup-depots : {nb_ok} OK, {nb_ko} en échec')
    return 1 if nb_ko else 0


if len(sys.argv) < 4:
    sys.exit('usage : setup-depots.py <base> <mot de passe admin de la pile> <projet> [coche|decoche|sans-maven|ecran]…')
sys.exit(principal(*sys.argv[1:]))
