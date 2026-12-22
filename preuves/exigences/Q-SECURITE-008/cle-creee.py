"""Q-SECURITE-008, cas C87 (RG-SECURITE-123 ; F-SECURITE-101, F-SECURITE-103) : sans clé de chiffrement fournie, Hangar crée
la sienne, une seule fois pour la grappe, sur le volume partagé, lisible par lui seul ; les instances et les redémarrages la
relisent.

La pile de démonstration donne toujours un fichier de clés (HANGAR_SECRETS_KEY_FILE, outils/installer.sh) : ce scénario monte
donc, à côté d'elle et sans la toucher, une petite grappe d'essai de deux serveurs (image du serveur de la pile, réseau
interne de la pile) **sans fichier de clés**, sur une base vide (hangar_c87, dans le PostgreSQL de la pile) et un volume de
données vide (<projet>_c87). Tout est retiré à la fin, quoi qu'il arrive.

python3 cle-creee.py <base> <mot de passe admin> <projet>, depuis l'hôte, dans le dépôt hangar-deploiement de la pile.
Depuis X-014 (RG-SECURITE-151), la base neuve n'a plus de compte « admin » : le setup initial y est d'abord passé, avec le
jeton de la pile, et crée l'administrateur c87.admin, dont le mot de passe est tiré par le scénario.
- les deux serveurs démarrent en même temps sans clé : une seule clé est créée, <données>/secrets.key, droits 600, au
  propriétaire du processus serveur ; aucun autre fichier de clé (l'ancien keys/storage-secrets.key de STOCKAGE n'existe
  plus) ; les deux serveurs voient le même fichier ;
- un secret est enregistré par le serveur 1 (mot de passe de lecture d'un annuaire, chiffré par le service unique des
  secrets) ; le serveur 2 le déchiffre et s'en sert (« vérifier la connexion » de l'annuaire enregistré, sans redonner le
  mot de passe : joint) ; le serveur 1 aussi ;
- les deux serveurs redémarrent : la clé est inchangée (même empreinte, jamais affichée), le secret est toujours lu par les
  deux.
Mots de passe passés par fichiers d'environnement temporaires (600) ou l'environnement, jamais affichés ni dans une ligne de
commande. Code 0 si tout passe.
"""
import base64, json, os, pathlib, subprocess, sys, tempfile, time, urllib.error, urllib.request

IMAGE_PY = 'python:3.12-slim'
BASE_C87 = 'hangar_c87'
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


def valeur_env(cle):
    v = os.environ.get(cle)
    if v:
        return v
    racine = pathlib.Path(__file__).resolve().parents[3]
    for f in (racine / '.env', racine / '.env.example'):
        if f.is_file():
            for ligne in f.read_text(encoding='utf-8').splitlines():
                if ligne.startswith(cle + '='):
                    return ligne.split('=', 1)[1].strip()
    sys.exit(f'{cle} introuvable')


def sh(*args, check=False, sortie=False):
    r = subprocess.run(list(args), stdout=subprocess.PIPE if sortie else subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
    if check and r.returncode:
        raise RuntimeError(f'commande en échec : {args[0]} {args[1] if len(args) > 1 else ""}')
    return r.stdout if sortie else r.returncode


def hote(_base, mdp, projet):
    modele = f'{projet}-backend-1-1'
    pg = f'{projet}-postgres-1'
    rep = f'{projet}-repartiteur-1'
    image = sh('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
    env = [l for l in sh('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele, sortie=True).splitlines() if l]
    garde = [l for l in env if l.split('=', 1)[0] not in ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG',
                                                          'LANGUAGE', 'LC_ALL', 'JAVA_VERSION', 'HANGAR_DB_URL')]
    utilisateur_db = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
    noms = [f'{projet}-c87-1', f'{projet}-c87-2']
    volume = f'{projet}_c87'
    fichiers = []
    try:
        for n in noms:
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', volume)
        sh('docker', 'exec', pg, 'psql', '-q', '-U', utilisateur_db, '-d', 'postgres', '-c', f'drop database if exists {BASE_C87} with (force)')
        sh('docker', 'exec', pg, 'psql', '-q', '-U', utilisateur_db, '-d', 'postgres', '-c', f'create database {BASE_C87}', check=True)
        sh('docker', 'volume', 'create', volume, check=True)
        for i, n in enumerate(noms, 1):
            f = tempfile.NamedTemporaryFile('w', suffix='.env', delete=False)
            os.chmod(f.name, 0o600)
            f.write('\n'.join(garde + [f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_C87}', f'HANGAR_NOEUD=c87-{i}']) + '\n')
            f.close(); fichiers.append(f.name)
            verif('aucun fichier de clés donné au serveur c87-%d' % i,
                  any(l.startswith('HANGAR_SECRETS_KEY_FILE=') for l in open(f.name, encoding='utf-8')), False)
        # Les deux en même temps : une seule clé doit en sortir.
        for i, n in enumerate(noms, 1):
            sh('docker', 'run', '-d', '--name', n, '--network', f'{projet}_interne', '--network-alias', f'c87-{i}',
               '-v', f'{volume}:/var/lib/hangar', '--env-file', fichiers[i - 1], image, check=True)

        def sains():
            return all(sh('docker', 'exec', rep, 'curl', '-sf', f'http://c87-{i}:8080/actuator/health') == 0 for i in (1, 2))

        def attendre_sains():
            limite = time.time() + 420
            while time.time() < limite:
                if sains():
                    return True
                time.sleep(5)
            return False

        verif('grappe d\'essai sans clé démarrée (deux serveurs sains)', attendre_sains(), True)

        def cles(n):
            return sh('docker', 'exec', n, 'sh', '-c', 'find /var/lib/hangar -name "*.key" -o -name "keys.json" | sort', sortie=True).split()

        def droits(n):
            return sh('docker', 'exec', n, 'sh', '-c', 'stat -c "%a %u" /var/lib/hangar/secrets.key; id -u', sortie=True).split()

        def empreinte(n):
            return sh('docker', 'exec', n, 'sha256sum', '/var/lib/hangar/secrets.key', sortie=True).split()[:1]

        verif('une seule clé sur le volume partagé (c87-1)', cles(noms[0]), ['/var/lib/hangar/secrets.key'])
        verif('la même vue par c87-2', cles(noms[1]), ['/var/lib/hangar/secrets.key'])
        d = droits(noms[0])
        verif('clé lisible par Hangar seul : droits 600, au propriétaire du processus serveur', (d[0], d[1] == d[2]) if len(d) == 3 else d, ('600', True))
        e1 = empreinte(noms[0])
        verif('même clé pour les deux serveurs (empreintes comparées, non affichées)', e1 == empreinte(noms[1]) and bool(e1), True)

        # Base neuve : le setup initial est à passer (X-014, D-032), avec le jeton de la pile (HANGAR_SETUP_TOKEN, copié de
        # l'environnement de backend-1) ; il crée l'administrateur c87.admin (mot de passe tiré ici, jamais affiché).
        jeton = next((l.split('=', 1)[1] for l in garde if l.startswith('HANGAR_SETUP_TOKEN=')), '')
        secret_admin = 'c87-' + base64.b16encode(os.urandom(8)).decode().lower() + '7'

        def interne(phase):
            envi = dict(os.environ, HANGAR_C87_ADMIN=secret_admin, HANGAR_C87_JETON=jeton,
                        HANGAR_C87_LDAP=valeur_env('HANGAR_LDAP_LECTURE_MOT_DE_PASSE'))
            r = subprocess.run(['docker', 'run', '--rm', '--network', f'{projet}_interne', '-e', 'HANGAR_C87_ADMIN', '-e',
                                'HANGAR_C87_JETON', '-e', 'HANGAR_C87_LDAP', '-v', f'{pathlib.Path(__file__).resolve().parent}:/x:ro', IMAGE_PY, 'python',
                                '-u', '-I', '/x/cle-creee.py', '--interne', phase], env=envi)
            return r.returncode

        verif('secret enregistré par c87-1, lu par c87-1 et c87-2', interne('avant'), 0)
        for n in noms:
            sh('docker', 'restart', n, check=True)
        verif('les deux serveurs redémarrés', attendre_sains(), True)
        verif('clé inchangée après le redémarrage', empreinte(noms[0]) == e1 and empreinte(noms[1]) == e1, True)
        verif('une seule clé, toujours', cles(noms[0]), ['/var/lib/hangar/secrets.key'])
        verif('secret toujours lu par c87-1 et c87-2 après le redémarrage', interne('apres'), 0)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        for n in noms:
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', volume)
        sh('docker', 'exec', pg, 'psql', '-q', '-U', utilisateur_db, '-d', 'postgres', '-c', f'drop database if exists {BASE_C87} with (force)')
        for f in fichiers:
            os.unlink(f)
        print('grappe d\'essai, volume et base retirés', flush=True)
    print(f'cle-creee : {ok} OK, {ko} en échec')
    return 1 if ko else 0


if len(sys.argv) == 4:
    sys.exit(hote(*sys.argv[1:]))
if len(sys.argv) != 3 or sys.argv[1] != '--interne' or sys.argv[2] not in ('avant', 'apres'):
    sys.exit('usage : cle-creee.py <base> <mot de passe admin> <projet>')

# ---- dans le réseau interne -------------------------------------------------------------------------------------------
API = {1: 'http://c87-1:8080/api/v1', 2: 'http://c87-2:8080/api/v1'}
ADMIN = 'Basic ' + base64.b64encode(f"c87.admin:{os.environ['HANGAR_C87_ADMIN']}".encode()).decode()


def passer_setup():
    """Setup initial de la grappe d'essai (X-014) : comptes locaux, administrateur c87.admin, rien d'autre."""
    import http.cookiejar
    pot = http.cookiejar.CookieJar()
    ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(pot))

    def appel(m, path, body=None):
        h = {'Accept': 'application/json', 'Content-Type': 'application/json'}
        x = next((c.value for c in pot if c.name == 'XSRF-TOKEN'), None)
        if x and m != 'GET':
            h['X-XSRF-TOKEN'] = x
        r = urllib.request.Request(API[1] + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
        try:
            with ouvreur.open(r, timeout=120) as rep:
                return rep.status, json.loads(rep.read() or b'{}')
        except urllib.error.HTTPError as e:
            return e.code, {}

    c, etat = appel('GET', '/setup')
    if not etat.get('required'):
        return True
    c, etat = appel('POST', '/setup/session', {'token': os.environ.get('HANGAR_C87_JETON', '')})
    if c != 200:
        return f'session {c}'
    ids = [e['id'] for e in etat.get('steps') or []]
    corps = {'public-address': {'publicAddress': 'http://c87.example.org'},
             'https-certificate': {'mode': 'self-signed', 'certificate': None, 'privateKey': None},
             'encryption-key': {'confirmed': True},
             'formats': {'formats': {f: True for f in ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')}},
             'storage': {'kind': 'file', 's3': None}, 'default-repositories': {'create': False},
             'sign-in-sources': {'ldap': None, 'saml': None, 'oidc': None},
             'passwords-and-sessions': {'minimumLength': 8, 'requireUpperCase': False, 'requireLowerCase': False,
                                        'requireDigit': False, 'requireOther': False, 'sessionTimeoutMinutes': 30},
             'administrator-account': {'userId': 'c87.admin', 'firstName': 'C87', 'lastName': 'Essai',
                                       'email': 'c87.admin@example.org', 'password': os.environ['HANGAR_C87_ADMIN']},
             'guest-access': {'enabled': False}, 'email': {'sendEmail': False, 'smtp': None},
             'updates': {'enabled': False, 'url': None}}
    for i in ids:
        if i in corps:
            if i == 'encryption-key':
                appel('GET', '/setup/steps/encryption-key')
            c, _ = appel('PUT', f'/setup/steps/{i}', corps[i])
            if c != 200:
                return f'étape {i} : {c}'
    c, _ = appel('POST', '/setup/finish')
    if c != 200:
        return f'fin {c}'
    for _ in range(10):
        if appel('GET', '/setup')[1].get('required') is False:
            return True
        time.sleep(1)
    return 'setup encore requis'
LDAP = os.environ['HANGAR_C87_LDAP']
NOM = 'C87 directory'


def api(i, m, path, body=None):
    h = {'Authorization': ADMIN, 'Accept': 'application/json'}
    if body is not None:
        h['Content-Type'] = 'application/json'
    r = urllib.request.Request(API[i] + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=40); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    txt = resp.read()
    try:
        return code, json.loads(txt or b'{}')
    except ValueError:
        return code, {}


CONNEXION = {'name': NOM, 'protocol': 'ldap', 'host': 'openldap', 'port': 389, 'useTrustStore': False, 'searchBase': 'dc=example,dc=org',
             'authScheme': 'simple', 'saslRealm': None, 'authUsername': 'cn=readonly,dc=example,dc=org', 'connectionTimeoutSeconds': 30,
             'retryDelaySeconds': 300, 'maxIncidents': 3}
GROUPES = {'userBaseDn': 'ou=people', 'userSubtree': False, 'userObjectClass': 'inetOrgPerson', 'userLdapFilter': None,
           'userIdAttribute': 'uid', 'userRealNameAttribute': 'cn', 'userEmailAttribute': 'mail', 'userPasswordAttribute': None,
           'ldapGroupsAsRoles': True, 'groupType': 'static', 'groupBaseDn': 'ou=groups', 'groupSubtree': False,
           'groupObjectClass': 'groupOfUniqueNames', 'groupIdAttribute': 'cn', 'groupMemberAttribute': 'uniqueMember',
           'groupMemberFormat': 'uid=${username},ou=people,dc=example,dc=org', 'userMemberOfAttribute': None}


def joint(i, sid):
    c, js = api(i, 'POST', '/security/ldap/verify-connection', {'serverId': sid, 'connection': dict(CONNEXION, authPassword=None)})
    return js.get('success') if c == 200 else f'HTTP {c}'


def ident():
    c, js = api(1, 'GET', '/security/ldap/servers')
    return next((s['id'] for s in js.get('items', []) if s.get('name') == NOM), None)


if sys.argv[2] == 'avant':
    verif('setup initial de la grappe d\'essai passé (X-014), administrateur c87.admin', passer_setup(), True)
    c, js = api(1, 'POST', '/security/ldap/servers', {'connection': dict(CONNEXION, authPassword=LDAP), 'userAndGroup': GROUPES})
    verif('annuaire et son mot de passe enregistrés par c87-1', c, 201)
    sid = js.get('id')
    c, js = api(2, 'GET', f'/security/ldap/servers/{sid}')
    verif('c87-2 : mot de passe jamais rendu en clair', (c, js.get('connection', {}).get('authPassword') in (None, '********')), (200, True))
    deadline = time.time() + 5
    while joint(2, sid) is not True and time.time() < deadline:
        time.sleep(0.3)
    verif('c87-2 déchiffre le mot de passe enregistré par c87-1 (annuaire joint)', joint(2, sid), True)
    verif('c87-1 aussi', joint(1, sid), True)
else:
    sid = ident()
    verif('c87-2 après redémarrage : annuaire joint avec le mot de passe enregistré', joint(2, sid), True)
    verif('c87-1 après redémarrage : annuaire joint', joint(1, sid), True)
    api(1, 'DELETE', f'/security/ldap/servers/{sid}')
print(f'cle-creee ({sys.argv[2]}) : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
