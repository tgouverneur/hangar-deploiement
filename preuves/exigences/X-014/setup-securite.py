"""X-014, D-032 : le setup initial d'une installation neuve, partie SECURITE (F-SECURITE-069, F-SECURITE-110 à 116 ;
RG-SECURITE-145 à 152). Joué comme les scénarios de Q-TRAITEMENTS-007 (fichier <preuves>/<F-…>/scenario).

Le setup ne se passe qu'une fois par base : la pile qui rejoue les preuves l'a déjà fini. Ce scénario monte donc, à côté
d'elle et sans la toucher, une installation neuve d'essai : un serveur (image du serveur de la pile, réseau interne de la
pile, base vide hangar_x014 dans le PostgreSQL de la pile, volume de données vide, **sans fichier de clés** : la clé est
créée par Hangar, **avec** HANGAR_ADMIN_PASSWORD et HANGAR_SECURITY_RANDOM_PASSWORD posés, pour voir qu'ils ne créent
rien) et un jeu d'écrans (image des écrans de la pile, qui relaie /api/ à ce serveur par son point d'extension
/etc/nginx/hangar.d/, port publié sur 127.0.0.1). Deux passes, chacune sur une base et un volume neufs :

1. « api » : par l'API, depuis l'hôte : avant le setup, seul anonymous existe, aucun fichier admin.password, l'avertissement
   de RG-SECURITE-151 est au journal, tout est refusé (503 setup.required) ; jeton faux refusé, juste accepté ; chaque
   étape de SECURITE, refus compris (clé montrée une fois, deux SSO, annuaire injoignable, longueur, nom partagé,
   politique, choix de l'invité) ; les autres étapes avec les choix de la démonstration ; fin ; puis : jeton refusé
   (409), plus aucun compte par défaut (admin refusé), seuls l'administrateur nominatif et anonymous, royaumes local,
   ldap, oauth2 dans cet ordre, annuaire et OIDC enregistrés, utilisateur de l'annuaire connecté, invité permis, politique
   appliquée à un nouveau mot de passe, délai d'inactivité écrit dans « Interface settings », clé jamais rendue ;
   Puis (Q-SECURITE-013, F-SECURITE-117, RG-SECURITE-153, cas C115 et C116) : un « Finish » refusé avant la dernière
   étape (400 setup.step.invalid), puis, après la fin, le journal d'audit lu par l'API des journaux avec l'administrateur
   créé : une seule ligne setup / finished, au nom de l'assistant, avec le compte, l'annuaire, OIDC, les invités, la
   politique, le délai et la clé ; aucun des secrets saisis (mots de passe, secret OIDC, clé, jeton), ni le compte de
   liaison à l'annuaire ;
2. « installation » (Q-INSTALLATION-002, F-SECURITE-112, RG-SECURITE-145, cas C114) : fichier de clés marqué
   "createdBy": "installation", comme le posent l'installeur VM et le chart (RG-INSTALLATION-008) : source installation,
   valeur et identifiant k1 montrés une fois, refus sans confirmation, plus rendus ensuite ; setup fini (comptes locaux
   seuls, invités refusés) et ligne d'audit avec encryptionKeySource installation, sans la valeur ; puis un fichier de clés
   sans marqueur (clé du déploiement) : source deployment, ni valeur ni fichier, confirmation non demandée ;
3. « ecran » : l'assistant à l'écran (Playwright, exigences/X-014/assistant-securite.ecran.ts, conteneur Playwright de
   [rejouer-preuves]) : jeton, chaque étape de SECURITE avec ses refus, récapitulatif, « Hangar is ready », connexion de
   l'administrateur créé, ligne d'audit « installation terminée » lue à l'écran (Operations > Logs) ; puis, par l'API :
   admin refusé, seuls l'administrateur créé et anonymous ;
4. « ecran-installation » : la même chose avec le fichier de clés marqué "createdBy": "installation" (clé k1 montrée une
   fois à l'écran, ligne d'audit avec encryptionKeySource installation).

python3 setup-securite.py <base> <mot de passe admin> <projet> [passe…], depuis l'hôte, dans le dépôt hangar-deploiement de la pile.
Mots de passe et jeton passés par fichiers d'environnement temporaires (600) ou l'environnement, jamais affichés ni dans
une ligne de commande. Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import base64, http.cookiejar, json, os, pathlib, re, secrets, socket, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request

ICI = pathlib.Path(__file__).resolve().parent
PREUVES = ICI.parents[1]
IMG_PLAYWRIGHT = 'mcr.microsoft.com/playwright:v1.66.1-noble'
BASE_DB = 'hangar_x014'
ALIAS = 'x014-serveur'
AVERTISSEMENT = ('HANGAR_ADMIN_PASSWORD and HANGAR_SECURITY_RANDOM_PASSWORD are no longer used: '
                 'the administrator account is created by the setup wizard.')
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


def sh(*args, check=False, sortie=False, env=None):
    r = subprocess.run(list(args), stdout=subprocess.PIPE if sortie else subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       text=True, env=env)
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

    def texte(self, chemin):
        """GET d'une réponse en texte (contenu d'un fichier journal) : code HTTP et texte."""
        r = urllib.request.Request(self.base + '/api/v1' + chemin, headers={'Accept': 'text/plain, */*'})
        try:
            with self.ouvreur.open(r, timeout=120) as rep:
                return rep.status, rep.read().decode('utf-8', 'replace')
        except urllib.error.HTTPError as e:
            return e.code, ''


def audit_complet(c):
    """Le journal d'audit de chaque instance, lu par l'API des journaux (F-ADMIN-050 et suivantes) : {instance: texte}."""
    _, rep = c.appel('GET', '/logs/instances')
    textes = {}
    for i in (rep.get('items') if isinstance(rep, dict) else rep) or []:
        code, t = c.texte(f'/logs/instances/{urllib.parse.quote(str(i.get("id")))}/files/content?name=audit/audit.log&last=102400')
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


def ligne_d_audit(c):
    """Attend (15 s au plus) la ligne setup / finished : (lignes, textes)."""
    limite, lignes, textes = time.time() + 15, [], {}
    while time.time() < limite:
        textes = audit_complet(c)
        lignes = lignes_fin_du_setup(textes)
        if lignes:
            break
        time.sleep(1)
    return lignes, textes


ATTRIBUTS_C115 = ('administrator', 'administratorName', 'administratorEmail', 'administratorRoles', 'realms', 'ldap', 'ldapUrl',
                  'sso', 'anonymousAccess', 'passwordMinimumLength', 'passwordRequireUpperCase', 'passwordRequireLowerCase',
                  'passwordRequireDigit', 'passwordRequireOther', 'passwordPolicyFromDeployment', 'sessionTimeoutMinutes',
                  'encryptionKeyId', 'encryptionKeySource', 'httpsCertificate')


def verif_audit(c, attendus, secrets_saisis, interdits_ligne=()):
    """C115, C116, RG-SECURITE-153 : une seule ligne setup / finished, ses attributs, aucun secret."""
    lignes, textes = ligne_d_audit(c)
    verif('C115 : audit.log lisible par l\'API des journaux (200)', (len(textes) > 0, None in textes.values()), (True, False))
    verif('C115, C116 : une seule ligne setup / finished (rien pour le « Finish » refusé)', len(lignes), 1)
    ligne = lignes[0] if lignes else {}
    attr = ligne.get('attributes') or {}
    verif('C115 : contexte system, initiateur setup-wizard/<adresse IP>',
          (ligne.get('context'), bool(re.fullmatch(r'setup-wizard/[0-9a-fA-F.:]+', ligne.get('initiator') or ''))), ('system', True))
    verif('RG-SECURITE-153 : les attributs de la règle, tous en texte',
          (sorted(attr) == sorted(ATTRIBUTS_C115), all(isinstance(v, str) for v in attr.values())), (True, True))
    verif('C115 : valeurs (compte créé, rôle, royaumes, annuaire, SSO, invités, politique, délai, clé, certificat)',
          {k: attr.get(k) for k in attendus}, attendus)
    tout = '\n'.join(t or '' for t in textes.values())
    verif('C115 : aucun secret saisi (mots de passe, secret OIDC, valeur de la clé, jeton) dans la ligne ni dans audit.log',
          (len(secrets_saisis), any(s in json.dumps(ligne) for s in secrets_saisis), any(s in tout for s in secrets_saisis)),
          (len(secrets_saisis), False, False))
    if interdits_ligne:
        verif('RG-SECURITE-153 : ni le compte de liaison à l\'annuaire dans la ligne',
              any(s in json.dumps(ligne) for s in interdits_ligne), False)
    return attr


def erreurs(rep):
    """Les (champ, code, message) d'un problème rendu."""
    return [(e.get('field'), e.get('code'), e.get('message')) for e in (rep or {}).get('errors') or []]


class Installation:
    """Un serveur neuf et ses écrans, à côté de la pile."""

    def __init__(self, projet, mdp_admin):
        self.projet = projet
        modele = f'{projet}-backend-1-1'
        self.image = sh('docker', 'inspect', '-f', '{{.Config.Image}}', modele, sortie=True).strip()
        self.image_ecrans = sh('docker', 'inspect', '-f', '{{.Config.Image}}', f'{projet}-frontend-1-1', sortie=True).strip()
        env = [l for l in sh('docker', 'inspect', '-f', '{{range .Config.Env}}{{println .}}{{end}}', modele, sortie=True).splitlines() if l]
        retires = ('HANGAR_SECRETS_KEY_FILE', 'HANGAR_NOEUD', 'PATH', 'JAVA_HOME', 'LANG', 'LANGUAGE', 'LC_ALL', 'JAVA_VERSION',
                   'HANGAR_DB_URL', 'HANGAR_SETUP_TOKEN', 'HANGAR_ADMIN_PASSWORD', 'HANGAR_SECURITY_RANDOM_PASSWORD',
                   'HANGAR_PASSWORD_POLICY', 'HANGAR_PASSWORD_POLICY_MESSAGE')
        self.env = [l for l in env if l.split('=', 1)[0] not in retires]
        self.db_user = next(l.split('=', 1)[1] for l in env if l.startswith('HANGAR_DB_USER='))
        self.mdp_admin = mdp_admin
        self.pg = f'{projet}-postgres-1'
        self.rep = f'{projet}-repartiteur-1'
        self.serveur = f'{projet}-x014-serveur'
        self.ecrans = f'{projet}-x014-ecrans'
        self.volume = f'{projet}_x014'
        self.port = port_libre()
        self.base = f'http://127.0.0.1:{self.port}'
        self.jeton = secrets.token_urlsafe(32)
        self.dossier = tempfile.mkdtemp(prefix='x014-')
        self.valeur_cle = None

    def psql(self, sql, sortie=False):
        return sh('docker', 'exec', self.pg, 'psql', '-qAt', '-U', self.db_user, '-d', 'postgres' if not sortie else BASE_DB,
                  '-c', sql, sortie=sortie)

    def retirer(self):
        for n in (self.ecrans, self.serveur):
            sh('docker', 'rm', '-f', n)
        sh('docker', 'volume', 'rm', self.volume)
        self.psql(f'drop database if exists {BASE_DB} with (force)')

    def fichier_de_cles(self, marque):
        """Un fichier de clés k1 comme le posent l'installeur VM et le chart (RG-INSTALLATION-008) : marqué
        "createdBy": "installation" si marque, sinon tel que le donne un exploitant (clé du déploiement). 0644 : lu par
        l'utilisateur du conteneur. La valeur n'est jamais affichée."""
        self.valeur_cle = base64.b64encode(secrets.token_bytes(32)).decode()
        contenu = {'active': 'k1', 'keys': [{'id': 'k1', 'key': self.valeur_cle}]}
        if marque:
            contenu = {'createdBy': 'installation', **contenu}
        chemin = os.path.join(self.dossier, 'keys.json')
        with open(os.open(chemin, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o644), 'w', encoding='utf-8') as f:
            f.write(json.dumps(contenu) + '\n')
        os.chmod(chemin, 0o644)
        os.chmod(self.dossier, 0o755)
        return chemin

    def demarrer(self, cles=None):
        """cles : None (pas de fichier : clé créée par Hangar), 'installation' (fichier marqué) ou 'deploiement'."""
        self.retirer()
        self.valeur_cle = None
        montage = []
        if cles:
            montage = ['-v', f'{self.fichier_de_cles(cles == "installation")}:/etc/hangar/secrets/keys.json:ro']
        if self.psql(f'create database {BASE_DB}'):
            raise RuntimeError('base d\'essai non créée')
        sh('docker', 'volume', 'create', self.volume, check=True)
        fichier = os.path.join(self.dossier, 'serveur.env')
        with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
            f.write('\n'.join(self.env + [
                f'HANGAR_DB_URL=jdbc:postgresql://postgres:5432/{BASE_DB}', 'HANGAR_NOEUD=x014',
                f'HANGAR_SETUP_TOKEN={self.jeton}',
                # RG-SECURITE-151 : posés, ils ne créent rien (avertissement au journal).
                f'HANGAR_ADMIN_PASSWORD={self.mdp_admin}', 'HANGAR_SECURITY_RANDOM_PASSWORD=true']
                + (['HANGAR_SECRETS_KEY_FILE=/etc/hangar/secrets/keys.json'] if cles else [])) + '\n')
        sh('docker', 'run', '-d', '--name', self.serveur, '--network', f'{self.projet}_interne', '--network-alias', ALIAS,
           '-v', f'{self.volume}:/var/lib/hangar', *montage, '--env-file', fichier, self.image, check=True)
        os.unlink(fichier)
        limite = time.time() + 420
        while time.time() < limite:
            if sh('docker', 'exec', self.rep, 'curl', '-sf', f'http://{ALIAS}:8080/actuator/health') == 0:
                break
            time.sleep(5)
        else:
            raise RuntimeError('serveur d\'essai pas sain en 420 s')
        conf = os.path.join(self.dossier, 'x014.conf')
        with open(conf, 'w', encoding='utf-8') as f:
            f.write('location /api/ {\n  proxy_pass http://%s:8080;\n  proxy_http_version 1.1;\n'
                    '  proxy_set_header Host $http_host;\n  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n'
                    '  proxy_set_header X-Forwarded-Proto $scheme;\n  proxy_set_header X-Forwarded-Host $http_host;\n'
                    '  proxy_set_header Connection "";\n  proxy_pass_header Server;\n}\n' % ALIAS)
        os.chmod(conf, 0o644)
        os.chmod(self.dossier, 0o755)
        sh('docker', 'create', '--name', self.ecrans, '--network', f'{self.projet}_interne', '-p', f'127.0.0.1:{self.port}:80',
           '-v', f'{conf}:/etc/nginx/hangar.d/x014.conf:ro', self.image_ecrans, check=True)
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

    def journal(self):
        r = subprocess.run(['docker', 'logs', self.serveur], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        return r.stdout

    def fichiers_admin_password(self):
        return sh('docker', 'exec', self.serveur, 'sh', '-c', 'find / -xdev -iname "admin.password" 2>/dev/null; '
                  'find /var/lib/hangar -iname "admin.password" 2>/dev/null', sortie=True).split()

    def utilisateurs_en_base(self):
        return sorted(self.psql('select id from utilisateur', sortie=True).split())


def avant_setup(inst):
    """Ce qu'une installation neuve a, avant tout setup."""
    c = Client(inst.base)
    code, rep = c.appel('GET', '/setup')
    verif('installation neuve : setup requis, pas de session', (code, rep.get('required'), rep.get('session')), (200, True, False))
    code, rep = c.appel('GET', '/security/users?source=local')
    verif('avant le setup, tout le reste est refusé (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    code, rep = c.appel('POST', '/session', {'username': 'admin', 'password': inst.mdp_admin})
    verif('avant le setup, aucune connexion (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    verif('F-SECURITE-110 : au premier démarrage, seul anonymous est créé (table utilisateur)', inst.utilisateurs_en_base(), ['anonymous'])
    verif('F-SECURITE-069 : aucun fichier admin.password', inst.fichiers_admin_password(), [])
    verif('F-SECURITE-111 : HANGAR_ADMIN_PASSWORD et HANGAR_SECURITY_RANDOM_PASSWORD posés : avertissement au journal',
          AVERTISSEMENT in inst.journal(), True)


def ouvrir(inst):
    c = Client(inst.base)
    code, rep = c.appel('POST', '/setup/session', {'token': inst.jeton[:-1] + ('A' if inst.jeton[-1] != 'A' else 'B')})
    verif('jeton faux : 401 setup.token.invalid', (code, rep.get('code')), (401, 'setup.token.invalid'))
    code, rep = c.appel('POST', '/setup/session', {'token': ''})
    verif('jeton vide : 400, champ token', (code, [e[:2] for e in erreurs(rep)]), (400, [('token', 'setup.token.required')]))
    code, etat = c.appel('POST', '/setup/session', {'token': inst.jeton})
    verif('jeton juste : session de setup ouverte', code, 200)
    return c, etat


ETAPES_SECURITE = ['encryption-key', 'sign-in-sources', 'passwords-and-sessions', 'administrator-account', 'guest-access']


def passe_api(inst):
    avant_setup(inst)
    c, etat = ouvrir(inst)
    ids = [e['id'] for e in etat.get('steps') or []]
    verif('les cinq étapes de SECURITE sont offertes, dans l\'ordre', [i for i in ids if i in ETAPES_SECURITE], ETAPES_SECURITE)
    verif('mode de déploiement compose', etat.get('deploymentMode'), 'compose')

    # SOCLE : adresse publique (choix de la démonstration).
    code, _ = c.appel('PUT', '/setup/steps/public-address', {'publicAddress': inst.base})
    verif('public-address enregistrée', code, 200)

    # F-SECURITE-112, RG-SECURITE-145 : clé de chiffrement montrée une fois.
    code, cle = c.appel('GET', '/setup/steps/encryption-key')
    kid = cle.get('keyId') or ''
    verif('encryption-key : clé créée par Hangar (source hangar), identifiant k-<12 hex>',
          (code, cle.get('source'), len(kid) == 14 and kid.startswith('k-')), (200, 'hangar', True))
    fichier = cle.get('keyFile') or {}
    verif('encryption-key : valeur et fichier de clés montrés (actif = identifiant, même valeur)',
          (bool(cle.get('key')), fichier.get('active') == kid,
           [k.get('key') for k in fichier.get('keys') or [] if k.get('id') == kid] == [cle.get('key')]), (True, True, True))
    code, rep = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': False})
    verif('encryption-key : non confirmée → 400 « Confirm that you have stored the key. »', (code, erreurs(rep)),
          (400, [('confirmed', 'setup.encryption-key.not-confirmed', 'Confirm that you have stored the key.')]))
    code, _ = c.appel('GET', '/setup/steps/encryption-key')
    code, rep = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('encryption-key : confirmée', code, 200)
    code, cle2 = c.appel('GET', '/setup/steps/encryption-key')
    verif('encryption-key : une fois confirmée, la valeur n\'est plus jamais rendue',
          (code, cle2.get('keyId') == kid, cle2.get('key'), cle2.get('keyFile')), (200, True, None, None))
    code, etat = c.appel('GET', '/setup')
    verif('le brouillon du setup ne contient pas la valeur de la clé', cle.get('key') in json.dumps(etat), False)

    # FORMATS, STOCKAGE, DEPOTS (choix de la démonstration ; dépôts par défaut non créés : plus court).
    code, _ = c.appel('PUT', '/setup/steps/formats', {'formats': {f: True for f in ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')}})
    verif('formats enregistrés', code, 200)
    code, _ = c.appel('PUT', '/setup/steps/storage', {'kind': 'file', 's3': None})
    verif('storage enregistré', code, 200)
    if 'default-repositories' in ids:
        code, _ = c.appel('PUT', '/setup/steps/default-repositories', {'create': False})
        verif('default-repositories enregistré', code, 200)

    # F-SECURITE-115, RG-SECURITE-146 : sources de connexion.
    ldap_mdp = valeur_env('HANGAR_LDAP_LECTURE_MOT_DE_PASSE')
    connexion = {'name': 'X014 directory', 'protocol': 'ldap', 'host': 'openldap', 'port': 389, 'useTrustStore': False,
                 'searchBase': 'dc=example,dc=org', 'authScheme': 'simple', 'saslRealm': None,
                 'authUsername': 'cn=readonly,dc=example,dc=org', 'authPassword': ldap_mdp, 'connectionTimeoutSeconds': 30,
                 'retryDelaySeconds': 300, 'maxIncidents': 3}
    groupes = {'userBaseDn': 'ou=people', 'userSubtree': False, 'userObjectClass': 'inetOrgPerson', 'userLdapFilter': None,
               'userIdAttribute': 'uid', 'userRealNameAttribute': 'cn', 'userEmailAttribute': 'mail',
               'userPasswordAttribute': None, 'ldapGroupsAsRoles': True, 'groupType': 'static', 'groupBaseDn': 'ou=groups',
               'groupSubtree': False, 'groupObjectClass': 'groupOfUniqueNames', 'groupIdAttribute': 'cn',
               'groupMemberAttribute': 'uniqueMember', 'groupMemberFormat': 'uid=${username},ou=people,dc=example,dc=org',
               'userMemberOfAttribute': None}
    kc = 'http://keycloak:8080/realms/hangar/protocol/openid-connect'
    kc_nav = f'http://127.0.0.1:{valeur_env("HANGAR_PORT_KEYCLOAK", "8180")}/realms/hangar/protocol/openid-connect'
    oidc = {'clientId': 'hangar', 'clientSecret': valeur_env('HANGAR_KEYCLOAK_CLIENT_SECRET'),
            'authorizationUrl': kc_nav + '/auth', 'logoutUrl': kc_nav + '/logout', 'tokenUrl': kc + '/token',
            'jwksUrl': kc + '/certs', 'jwsAlgorithm': 'RS256', 'usernameClaim': 'preferred_username',
            'firstNameClaim': 'given_name', 'lastNameClaim': 'family_name', 'emailClaim': 'email', 'groupsClaim': 'groups',
            'exactMatchClaims': None, 'authorizationParameters': None, 'tokenRequestParameters': None}
    saml = {'idpMetadata': '<EntityDescriptor xmlns="urn:oasis:names:tc:SAML:2.0:metadata" entityID="urn:x014"/>',
            'entityId': inst.base + '/saml', 'validateResponseSignature': None, 'validateAssertionSignature': None,
            'defaultRole': None, 'usernameAttribute': 'uid', 'firstNameAttribute': None, 'lastNameAttribute': None,
            'emailAttribute': None, 'groupsAttribute': None}
    code, rep = c.appel('PUT', '/setup/steps/sign-in-sources', {'ldap': None, 'saml': saml, 'oidc': oidc})
    verif('sign-in-sources : SAML et OpenID Connect ensemble refusés (RG-SECURITE-061)',
          (code, ('oidc', 'securite.realms.active.two-sso') in [e[:2] for e in erreurs(rep)], erreurs(rep)), (400, True, erreurs(rep)))
    absent = dict(connexion, host='annuaire-absent.example.org')
    code, rep = c.appel('PUT', '/setup/steps/sign-in-sources', {'ldap': {'connection': absent, 'userAndGroup': groupes}, 'saml': None, 'oidc': None})
    verif('sign-in-sources : annuaire injoignable → étape refusée avec le message de la vérification',
          (code, [e[:2] for e in erreurs(rep)], 'annuaire-absent.example.org' in json.dumps(rep)),
          (400, [('ldap', 'setup.sign-in-sources.ldap-failed')], True))
    code, rep = c.appel('POST', '/setup/steps/sign-in-sources/test', {'ldap': {'connection': connexion, 'userAndGroup': groupes},
                                                                       'saml': None, 'oidc': None})
    verif('sign-in-sources : « Verify connection » de l\'annuaire de la pile', (code, rep.get('success')), (200, True))
    code, rep = c.appel('PUT', '/setup/steps/sign-in-sources', {'ldap': {'connection': connexion, 'userAndGroup': groupes},
                                                                 'saml': None, 'oidc': oidc})
    verif('sign-in-sources : annuaire LDAP de la pile et OpenID Connect enregistrés', code, 200)
    code, etat = c.appel('GET', '/setup')
    src = ((etat.get('draft') or {}).get('signInSources')) or {}
    verif('brouillon : mot de passe de l\'annuaire et secret OIDC jamais rendus',
          (src.get('ldapPasswordSet'), ldap_mdp in json.dumps(etat), oidc['clientSecret'] in json.dumps(etat)), (True, False, False))

    # F-SECURITE-116, RG-SECURITE-147, RG-SECURITE-148 : politique et délai d'inactivité.
    politique = {'minimumLength': 7, 'requireUpperCase': False, 'requireLowerCase': False, 'requireDigit': True,
                 'requireOther': False, 'sessionTimeoutMinutes': 45}
    code, rep = c.appel('PUT', '/setup/steps/passwords-and-sessions', politique)
    verif('passwords-and-sessions : longueur 7 refusée « Enter a length from 8 to 128. »',
          (code, [(e[0], e[2]) for e in erreurs(rep)]), (400, [('minimumLength', 'Enter a length from 8 to 128.')]))
    code, _ = c.appel('PUT', '/setup/steps/passwords-and-sessions', dict(politique, minimumLength=10))
    verif('passwords-and-sessions : 10 caractères dont un chiffre, 45 minutes', code, 200)

    # F-SECURITE-113, RG-SECURITE-149 : compte administrateur nominatif.
    mdp = 'x014-' + secrets.token_hex(6) + '7'
    compte = {'userId': 'x014.admin', 'firstName': 'Essai', 'lastName': 'Setup', 'email': 'x014.admin@example.org', 'password': mdp}
    for partage in ('admin', 'Administrator', 'ROOT', 'anonymous'):
        code, rep = c.appel('PUT', '/setup/steps/administrator-account', dict(compte, userId=partage))
        verif(f'administrator-account : nom partagé « {partage} » refusé',
              (code, [(e[0], e[2]) for e in erreurs(rep)]),
              (400, [('userId', 'Choose a personal username, not a shared one such as admin.')]))
    code, rep = c.appel('PUT', '/setup/steps/administrator-account', dict(compte, password='abcdefghijkl'))
    verif('administrator-account : mot de passe sans chiffre refusé par la politique de l\'étape précédente',
          (code, [(e[0], e[2]) for e in erreurs(rep)]), (400, [('password', 'Use at least 10 characters, with a digit.')]))
    code, rep = c.appel('PUT', '/setup/steps/administrator-account', dict(compte, email='pas-un-courriel'))
    verif('administrator-account : courriel invalide refusé (contrôles d\'un utilisateur local)',
          (code, [e[0] for e in erreurs(rep)]), (400, ['email']))
    code, _ = c.appel('PUT', '/setup/steps/administrator-account', compte)
    verif('administrator-account : x014.admin enregistré', code, 200)
    code, etat = c.appel('GET', '/setup')
    verif('brouillon : mot de passe de l\'administrateur jamais rendu', mdp in json.dumps(etat), False)

    # C116, RG-SECURITE-153 : « Finish » avant la dernière étape : refusé, aucune ligne d'audit (vu après la fin : une seule).
    code, rep = c.appel('POST', '/setup/finish')
    verif('C116 : « Finish » avec une étape non validée → 400 setup.step.invalid', (code, rep.get('code')), (400, 'setup.step.invalid'))

    # F-SECURITE-114, RG-SECURITE-150 : accès invité.
    code, rep = c.appel('PUT', '/setup/steps/guest-access', {'enabled': None})
    verif('guest-access : choix obligatoire', (code, [e[0] for e in erreurs(rep)]), (400, ['enabled']))
    code, _ = c.appel('PUT', '/setup/steps/guest-access', {'enabled': True})
    verif('guest-access : invités permis', code, 200)

    # ADMIN : courriel plus tard, contrôle des versions coupé (choix de la démonstration).
    code, _ = c.appel('PUT', '/setup/steps/email', {'sendEmail': False, 'smtp': None})
    verif('email enregistré', code, 200)
    if 'updates' in ids:
        code, _ = c.appel('PUT', '/setup/steps/updates', {'enabled': False, 'url': None})
        verif('updates enregistré', code, 200)
    verif('aucun compte créé avant la fin du setup', inst.utilisateurs_en_base(), ['anonymous'])

    code, rep = c.appel('POST', '/setup/finish')
    verif('fin du setup', code, 200)
    code, rep = c.appel('GET', '/setup')
    verif('après la fin : setup plus requis', (code, rep.get('required')), (200, False))
    code, rep = Client(inst.base).appel('POST', '/setup/session', {'token': inst.jeton})
    verif('après la fin : le jeton ne rouvre rien (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    code, rep = c.appel('GET', '/setup/steps/encryption-key')
    verif('après la fin : la clé n\'est plus rendue par aucune opération du setup', (code in (401, 409), cle.get('key') in json.dumps(rep)), (True, False))

    # Plus aucun compte par défaut (X-014 « Réussi quand », RG-SECURITE-151).
    for nom, secret in (('admin', inst.mdp_admin), ('administrator', inst.mdp_admin)):
        code, _ = Client(inst.base).appel('POST', '/session', {'username': nom, 'password': secret})
        verif(f'après le setup : « {nom} » ne se connecte pas', code, 401)
    verif('F-SECURITE-110 : en base, seuls l\'administrateur nominatif et anonymous', inst.utilisateurs_en_base(), ['anonymous', 'x014.admin'])
    verif('F-SECURITE-069 : toujours aucun fichier admin.password', inst.fichiers_admin_password(), [])

    a = Client(inst.base)
    code, rep = a.appel('POST', '/session', {'username': 'x014.admin', 'password': mdp})
    verif('F-SECURITE-113 : l\'administrateur créé se connecte', (code, rep.get('authenticated')), (200, True))
    code, rep = a.appel('GET', '/security/users/local/x014.admin')
    verif('F-SECURITE-113 : actif, rôle administrateur, nom et courriel de l\'étape',
          (code, rep.get('status'), 'hangar-admin' in (rep.get('roles') or []), rep.get('firstName'), rep.get('email')),
          (200, 'active', True, 'Essai', 'x014.admin@example.org'))
    code, rep = a.appel('GET', '/security/users?source=local')
    verif('F-SECURITE-110 : utilisateurs locaux : x014.admin et anonymous seulement',
          (code, sorted(u.get('userId') for u in rep.get('items') or [])), (200, ['anonymous', 'x014.admin']))
    code, rep = a.appel('GET', '/security/users/local/anonymous')
    verif('F-SECURITE-110 : anonymous, rôle invité, non supprimable',
          (code, 'hangar-anonymous' in (rep.get('roles') or []), rep.get('deletable')), (200, True, False))
    code, rep = a.appel('GET', '/security/sign-in-options')
    verif('F-SECURITE-069 : la page de connexion n\'annonce aucun fichier de mot de passe initial',
          (code, rep.get('initialAdminPasswordPath')), (200, None))

    code, rep = a.appel('GET', '/security/anonymous')
    verif('F-SECURITE-114 : accès anonyme activé avec anonymous et le royaume local',
          (code, rep.get('enabled'), rep.get('userId'), rep.get('realm')), (200, True, 'anonymous', 'local-authenticating'))
    code, rep = a.appel('GET', '/security/realms')
    verif('F-SECURITE-115 : royaumes actifs : local, ldap, oauth2, dans cet ordre',
          (code, (rep.get('active') or [])[:3]), (200, ['local-authenticating', 'ldap', 'oauth2']))
    code, rep = a.appel('GET', '/security/ldap/servers')
    verif('F-SECURITE-115 : l\'annuaire de l\'étape est enregistré', (code, [s.get('name') for s in rep.get('items') or []]), (200, ['X014 directory']))
    code, rep = a.appel('GET', '/security/oauth2')
    verif('F-SECURITE-115 : OpenID Connect enregistré, secret jamais rendu en clair',
          (code, rep.get('clientId'), oidc['clientSecret'] in json.dumps(rep)), (200, 'hangar', False))
    code, rep = Client(inst.base).appel('POST', '/session', {'username': 'ldapuser', 'password': valeur_env('HANGAR_DEMO_LDAP_MOT_DE_PASSE')})
    verif('F-SECURITE-115 : un utilisateur de l\'annuaire se connecte (royaume LDAP actif)', (code, rep.get('authenticated')), (200, True))

    nouveau = {'userId': 'x014.essai', 'firstName': 'Essai', 'lastName': 'Politique', 'email': 'x014.essai@example.org',
               'status': 'active', 'password': 'abcdefghijkl', 'roles': ['hangar-anonymous']}
    code, rep = a.appel('POST', '/security/local-users', nouveau)
    verif('F-SECURITE-116 : la politique du setup s\'applique à un nouveau mot de passe local',
          (code, [(e[0], e[2]) for e in erreurs(rep)]), (400, [('password', 'Use at least 10 characters, with a digit.')]))
    code, rep = a.appel('POST', '/security/local-users', dict(nouveau, password='abcdefgh12'))
    verif('F-SECURITE-116 : un mot de passe conforme est accepté', code, 201)
    a.appel('DELETE', '/security/users/local/x014.essai')
    code, rep = a.appel('GET', '/ui/state')
    verif('F-SECURITE-116 : délai d\'inactivité du setup écrit dans « Interface settings » (45 min)',
          (code, ((rep.get('values') or {}).get('uiSettings') or {}).get('inactivityTimeout')), (200, 45))
    verif('la clé montrée n\'apparaît pas dans le journal du serveur', cle.get('key') in inst.journal(), False)

    # Q-SECURITE-013, F-SECURITE-117, RG-SECURITE-153 (C115, C116) : la ligne d'audit « installation terminée », lue par
    # l'API des journaux avec l'administrateur créé.
    verif_audit(a, {'administrator': 'x014.admin', 'administratorName': 'Essai Setup', 'administratorEmail': 'x014.admin@example.org',
                    'administratorRoles': 'hangar-admin', 'realms': 'local,ldap,oauth2', 'ldap': 'X014 directory',
                    'ldapUrl': 'ldap://openldap:389', 'sso': 'oidc', 'anonymousAccess': 'true', 'passwordMinimumLength': '10',
                    'passwordRequireUpperCase': 'false', 'passwordRequireLowerCase': 'false', 'passwordRequireDigit': 'true',
                    'passwordRequireOther': 'false', 'passwordPolicyFromDeployment': 'false', 'sessionTimeoutMinutes': '45',
                    'encryptionKeyId': kid, 'encryptionKeySource': 'hangar', 'httpsCertificate': ''},
                [x for x in (mdp, ldap_mdp, oidc['clientSecret'], cle.get('key'), inst.jeton, inst.mdp_admin) if x],
                interdits_ligne=(connexion['authUsername'],))


def setup_court(inst, c, ids, compte, invites=False):
    """Les étapes avec les valeurs proposées (comptes locaux seuls), la clé déjà confirmée ; fin."""
    for etape, corps in (('public-address', {'publicAddress': inst.base}),
                         ('formats', {'formats': {f: True for f in ('maven2', 'apt', 'raw', 'docker', 'npm', 'pypi', 'helm')}}),
                         ('storage', {'kind': 'file', 's3': None}), ('default-repositories', {'create': False}),
                         ('sign-in-sources', {'ldap': None, 'saml': None, 'oidc': None}),
                         ('passwords-and-sessions', {'minimumLength': 12, 'requireUpperCase': False, 'requireLowerCase': False,
                                                     'requireDigit': False, 'requireOther': False, 'sessionTimeoutMinutes': 30}),
                         ('administrator-account', compte), ('guest-access', {'enabled': invites}),
                         ('email', {'sendEmail': False, 'smtp': None}), ('updates', {'enabled': False, 'url': None})):
        if etape in ids:
            code, rep = c.appel('PUT', f'/setup/steps/{etape}', corps)
            verif(f'{etape} enregistrée', (code, erreurs(rep)), (200, []))
    code, _ = c.appel('POST', '/setup/finish')
    verif('fin du setup', code, 200)


def passe_installation(inst):
    """C114 (RG-SECURITE-145, RG-INSTALLATION-008, Q-INSTALLATION-002) : clé créée par l'installation, puis clé du déploiement."""
    inst.demarrer(cles='installation')
    c, etat = ouvrir(inst)
    ids = [e['id'] for e in etat.get('steps') or []]
    code, cle = c.appel('GET', '/setup/steps/encryption-key')
    fichier = cle.get('keyFile') or {}
    verif('C114 : fichier marqué "createdBy": "installation" → source installation, identifiant k1',
          (code, cle.get('source'), cle.get('keyId')), (200, 'installation', 'k1'))
    verif('C114 : valeur montrée (celle du fichier) et fichier à garder (k1 actif, même valeur, sans createdBy)',
          (cle.get('key') == inst.valeur_cle, fichier.get('active'),
           [k.get('key') == inst.valeur_cle for k in fichier.get('keys') or [] if k.get('id') == 'k1'], 'createdBy' in fichier),
          (True, 'k1', [True], False))
    code, rep = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': False})
    verif('C114 : non confirmée → 400 « Confirm that you have stored the key. »', (code, erreurs(rep)),
          (400, [('confirmed', 'setup.encryption-key.not-confirmed', 'Confirm that you have stored the key.')]))
    code, _ = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': True})
    verif('C114 : confirmée', code, 200)
    code, cle2 = c.appel('GET', '/setup/steps/encryption-key')
    verif('C114 : ensuite key et keyFile à null, même identifiant, même source',
          (code, cle2.get('source'), cle2.get('keyId'), cle2.get('key'), cle2.get('keyFile')), (200, 'installation', 'k1', None, None))
    code, etat = c.appel('GET', '/setup')
    verif('C114 : brouillon : source et identifiant seulement, jamais la valeur',
          (((etat.get('draft') or {}).get('encryptionKey') or {}).get('source'), inst.valeur_cle in json.dumps(etat)), ('installation', False))
    mdp = 'x014-' + secrets.token_hex(6) + '7'
    compte = {'userId': 'x014.cle', 'firstName': 'Essai', 'lastName': 'Cle', 'email': 'x014.cle@example.org', 'password': mdp}
    setup_court(inst, c, ids, compte)
    code, rep = c.appel('GET', '/setup/steps/encryption-key')
    verif('C114 : après la fin, la clé n\'est plus rendue', (code in (401, 409), inst.valeur_cle in json.dumps(rep)), (True, False))
    a = Client(inst.base)
    code, _ = a.appel('POST', '/session', {'username': 'x014.cle', 'password': mdp})
    verif('l\'administrateur créé se connecte', code, 200)
    verif_audit(a, {'administrator': 'x014.cle', 'administratorRoles': 'hangar-admin', 'realms': 'local', 'ldap': '', 'sso': '',
                    'anonymousAccess': 'false', 'passwordMinimumLength': '12', 'sessionTimeoutMinutes': '30',
                    'encryptionKeyId': 'k1', 'encryptionKeySource': 'installation'},
                [mdp, inst.valeur_cle, inst.jeton, inst.mdp_admin])
    verif('C114 : la valeur de la clé n\'apparaît pas dans le journal du serveur', inst.valeur_cle in inst.journal(), False)

    # RG-SECURITE-145 : fichier sans marqueur (clé donnée par l'exploitant) : ni valeur, ni fichier, ni case.
    inst.demarrer(cles='deploiement')
    c, _ = ouvrir(inst)
    code, cle = c.appel('GET', '/setup/steps/encryption-key')
    verif('RG-SECURITE-145 : fichier sans marqueur → source deployment, k1, ni valeur ni fichier',
          (code, cle.get('source'), cle.get('keyId'), cle.get('key'), cle.get('keyFile'), inst.valeur_cle in json.dumps(cle)),
          (200, 'deployment', 'k1', None, None, False))
    code, rep = c.appel('PUT', '/setup/steps/encryption-key', {'confirmed': False})
    verif('RG-SECURITE-145 : clé du déploiement : confirmation non demandée (étape validée sans la case)', (code, erreurs(rep)), (200, []))


def passe_ecran(inst, cles=None):
    avant_setup(inst)
    mdp = 'x014-' + secrets.token_hex(6) + '7'
    fichier = os.path.join(inst.dossier, 'ecran.env')
    with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write(f'BASE_URL={inst.base}\nHANGAR_X014_JETON={inst.jeton}\nHANGAR_X014_MDP={mdp}\n'
                f'HANGAR_X014_ANCIEN={inst.mdp_admin}\nHANGAR_X014_CLE={cles or "hangar"}\n'
                f'HANGAR_X014_VALEUR_CLE={inst.valeur_cle or ""}\n')
    rapport = tempfile.mkdtemp(prefix='x014-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/x014.json npx playwright test --config exigences/X-014/playwright.config.ts '
              '--workers=1 --reporter=line,json exigences/X-014/assistant-securite.ecran.ts')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', fichier, '-v', f'{PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(fichier)
    try:
        donnees = json.load(open(os.path.join(rapport, 'x014.json'), encoding='utf-8'))
        stats = donnees.get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    verif('assistant à l\'écran (assistant-securite.ecran.ts) : toutes les étapes vertes', resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])

    for nom in ('admin', 'administrator'):
        code, _ = Client(inst.base).appel('POST', '/session', {'username': nom, 'password': inst.mdp_admin})
        verif(f'après le setup à l\'écran : « {nom} » ne se connecte pas', code, 401)
    verif('après le setup à l\'écran : seuls l\'administrateur créé et anonymous', inst.utilisateurs_en_base(), ['anonymous', 'x014.ecran'])
    a = Client(inst.base)
    code, _ = a.appel('POST', '/session', {'username': 'x014.ecran', 'password': mdp})
    verif('l\'administrateur créé à l\'écran se connecte', code, 200)
    code, rep = a.appel('GET', '/security/anonymous')
    verif('accès invité refusé, comme choisi à l\'écran (défaut « Require sign-in for everyone »)', (code, rep.get('enabled')), (200, False))
    code, rep = a.appel('GET', '/ui/state')
    verif('délai d\'inactivité choisi à l\'écran (20 min)', (code, ((rep.get('values') or {}).get('uiSettings') or {}).get('inactivityTimeout')), (200, 20))
    code, rep = a.appel('GET', '/security/realms')
    verif('comptes locaux seuls (défaut de l\'étape)', (code, (rep.get('active') or [])[:1], 'ldap' in (rep.get('active') or [])),
          (200, ['local-authenticating'], False))
    verif_audit(a, {'administrator': 'x014.ecran', 'administratorName': 'Essai Ecran', 'administratorRoles': 'hangar-admin',
                    'realms': 'local', 'sso': '', 'anonymousAccess': 'false', 'passwordMinimumLength': '10',
                    'passwordRequireDigit': 'true', 'sessionTimeoutMinutes': '20', 'encryptionKeySource': cles or 'hangar'},
                [x for x in (mdp, inst.jeton, inst.mdp_admin, inst.valeur_cle) if x])


def hote(_base, mdp, projet):
    inst = Installation(projet, mdp or valeur_env('HANGAR_ADMIN_PASSWORD', secrets.token_hex(12)))
    passes = [a for a in sys.argv[4:]] or ['api', 'installation', 'ecran', 'ecran-installation']
    try:
        for p in passes:
            print(f'--- passe {p} : installation neuve sur {inst.base}', flush=True)
            if p == 'api':
                inst.demarrer(); passe_api(inst)
            elif p == 'installation':
                passe_installation(inst)
            elif p == 'ecran':
                inst.demarrer(); passe_ecran(inst)
            elif p == 'ecran-installation':
                inst.demarrer(cles='installation'); passe_ecran(inst, cles='installation')
            else:
                raise RuntimeError(f'passe inconnue : {p}')
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        verif(f'scénario interrompu : {e}', False, True)
    finally:
        inst.retirer()
        subprocess.run(['rm', '-rf', inst.dossier])
        print('installation d\'essai (serveur, écrans, volume, base) retirée', flush=True)
    print(f'setup-securite : {ok} OK, {ko} en échec')
    return 1 if ko else 0


if __name__ == '__main__':
    # Importable (exigences/X-014/setup-aide.py reprend Installation, avant_setup et Client) : rien n'est lancé à l'import.
    if len(sys.argv) < 4:
        sys.exit('usage : setup-securite.py <base> <mot de passe admin> <projet> [api|installation|ecran|ecran-installation]…')
    sys.exit(hote(*sys.argv[1:4]))
