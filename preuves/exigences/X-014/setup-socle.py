"""Setup initial sur une installation neuve en mode vm (X-014, D-031, D-032) : preuve de F-SOCLE-077, F-SOCLE-078 et
F-SOCLE-079 (et du mode vm de F-SOCLE-076). Aucune opération de la pile gardée ne peut les jouer : son setup est fini une
fois pour toutes. D'où ce scénario (fichier <preuves>/<F-…>/scenario, comme Q-TRAITEMENTS-007), joué depuis l'hôte, en
dernier, seul, sous le verrou de la pile qui rejoue les preuves :
python3 setup-socle.py <base> <mot de passe admin> <projet>.

Il monte à côté de la pile une installation neuve et jetable (nom pn-<hasard>) : PostgreSQL, un serveur tiré de l'image
<projet>-backend:local avec HANGAR_DEPLOYMENT_MODE=vm et un jeton de setup tiré ici, et un relais nginx qui seul publie
un port sur 127.0.0.1 ; serveur et base sur un réseau interne sans sortie (BRIEF règle 14) ; clés des secrets de la pile
lues en lecture seule. Puis, par l'API, comme l'assistant :
- avant le jeton : GET /setup required, le reste refusé (503 setup.required), aucune connexion possible ;
- le jeton : faux 401, juste 200, mode vm, étapes dont « HTTPS certificate » ;
- « Public address » (RG-SOCLE-134) : pré-remplie, XSRF exigé, http refusé en vm, ? refusé, / final retiré ;
- « HTTPS certificate » (RG-SOCLE-135, -136) : pas PEM, hôte non couvert, clé qui ne correspond pas, expiré refusés ;
  certificat téléversé accepté (clé jamais rendue) ; changer l'adresse remet l'étape à revalider ; auto-signé retenu ;
- les autres étapes avec les valeurs du bloc « setup » de outils/demo/scenario.json (administrateur nominatif tiré ici) ;
- la fin : garde levée, jeton invalidé (409 setup.finished), capacité « Public address », certificat auto-signé
  temporaire de 30 jours dans <données>/tls (clé 600), aucun compte « admin » ni mot de passe par défaut ;
- après (RG-SOCLE-138, -139) : GET du certificat, contrôle d'état « HTTPS certificate », remplacement refusé puis
  accepté (signé par une autorité d'essai), nouvel auto-signé ; lecteur sans droit complet refusé.
À la fin, quoi qu'il arrive : conteneurs, réseaux et volume retirés. Code 0 si tout passe ; aucun secret affiché.
"""
import base64, datetime, http.cookiejar, json, os, secrets, subprocess, sys, time, urllib.error, urllib.request

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
U = secrets.token_hex(4)
NOM = f'pn-{U}'
RES_INT, RES_EXP = f'{NOM}-interne', f'{NOM}-expose'
PG, SRV, RELAIS, VOL = f'{NOM}-postgres', f'{NOM}-serveur', f'{NOM}-relais', f'{NOM}-donnees'
JETON = secrets.token_urlsafe(32)
MDP_BASE = secrets.token_urlsafe(18)
ADMIN_ID = f'preuve-admin-{U}'
ADMIN_MDP = secrets.token_urlsafe(18)
HOTE = 'hangar.example.org'
ICI = os.path.dirname(os.path.abspath(__file__))
SCENARIO_DEMO = os.path.join(ICI, '..', '..', '..', 'outils', 'demo', 'scenario.json')
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu!r}, attendu {attendu!r}', flush=True)


def docker(*args, verifier=True):
    r = subprocess.run(['docker', *args], capture_output=True, text=True)
    if verifier and r.returncode != 0:
        raise RuntimeError(f'docker {args[0]} {args[1] if len(args) > 1 else ""} : {r.stderr.strip()[:300]}')
    return r.stdout.strip()


# ------------------------------------------------------------------------------------------------ certificats d'essai
def cle():
    return ec.generate_private_key(ec.SECP256R1())


def pem_cle(k):
    return k.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                           serialization.NoEncryption()).decode()


def certificat(k, hote, debut, fin, emetteur=None, cle_emetteur=None):
    sujet = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, hote), x509.NameAttribute(NameOID.ORGANIZATION_NAME, 'Example')])
    b = (x509.CertificateBuilder().subject_name(sujet).issuer_name(emetteur or sujet).public_key(k.public_key())
         .serial_number(x509.random_serial_number()).not_valid_before(debut).not_valid_after(fin)
         .add_extension(x509.SubjectAlternativeName([x509.DNSName(hote)]), critical=False))
    return b.sign(cle_emetteur or k, hashes.SHA256()).public_bytes(serialization.Encoding.PEM).decode()


MAINTENANT = datetime.datetime.now(datetime.timezone.utc)
K1, K2 = cle(), cle()
CERT_BON = certificat(K1, HOTE, MAINTENANT - datetime.timedelta(days=1), MAINTENANT + datetime.timedelta(days=365))
CERT_AUTRE = certificat(K1, 'other.example.org', MAINTENANT - datetime.timedelta(days=1), MAINTENANT + datetime.timedelta(days=365))
CERT_EXPIRE = certificat(K1, HOTE, MAINTENANT - datetime.timedelta(days=60), MAINTENANT - datetime.timedelta(days=30))
KA = cle()
NOM_AC = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'Example Test CA'), x509.NameAttribute(NameOID.ORGANIZATION_NAME, 'Example')])
CERT_AC = (x509.CertificateBuilder().subject_name(NOM_AC).issuer_name(NOM_AC).public_key(KA.public_key())
           .serial_number(x509.random_serial_number()).not_valid_before(MAINTENANT - datetime.timedelta(days=2))
           .not_valid_after(MAINTENANT + datetime.timedelta(days=800))
           .add_extension(x509.BasicConstraints(ca=True, path_length=None), critical=True)
           .sign(KA, hashes.SHA256()).public_bytes(serialization.Encoding.PEM).decode())
CERT_SIGNE = certificat(K2, HOTE, MAINTENANT - datetime.timedelta(days=1), MAINTENANT + datetime.timedelta(days=365),
                        emetteur=NOM_AC, cle_emetteur=KA) + CERT_AC


# ------------------------------------------------------------------------------------------------ installation neuve
def monter():
    image = f'{PROJET}-backend:local'
    secrets_pile = next(m['Source'] for m in json.loads(docker('inspect', f'{PROJET}-backend-1-1'))[0]['Mounts']
                        if m['Destination'] == '/etc/hangar/secrets')
    docker('network', 'create', '--internal', RES_INT)
    docker('network', 'create', RES_EXP)
    docker('volume', 'create', VOL)
    docker('run', '-d', '--name', PG, '--network', RES_INT, '--network-alias', 'postgres', '-e', 'POSTGRES_DB=hangar',
           '-e', 'POSTGRES_USER=hangar', '-e', f'POSTGRES_PASSWORD={MDP_BASE}', 'postgres:17.5')
    for _ in range(60):
        if subprocess.run(['docker', 'exec', PG, 'pg_isready', '-U', 'hangar', '-d', 'hangar'], capture_output=True).returncode == 0:
            break
        time.sleep(2)
    env = {'HANGAR_DB_URL': 'jdbc:postgresql://postgres:5432/hangar', 'HANGAR_DB_USER': 'hangar',
           'HANGAR_DB_PASSWORD': MDP_BASE, 'HANGAR_DATA_DIR': '/var/lib/hangar', 'HANGAR_STORAGE_TYPE': 'fichier',
           'HANGAR_STORAGE_DIR': '/var/lib/hangar/blobs', 'HANGAR_SECRETS_KEY_FILE': '/etc/hangar/secrets/keys.json',
           'HANGAR_DEPLOYMENT_MODE': 'vm', 'HANGAR_SETUP_TOKEN': JETON, 'HANGAR_NOEUD': 'serveur',
           'HANGAR_JAVA_MIN_MEM': '256m', 'HANGAR_JAVA_MAX_MEM': '1g', 'HANGAR_DIRECT_MAX_MEM': '512m'}
    args = ['run', '-d', '--name', SRV, '--network', RES_INT, '--network-alias', 'serveur',
            '-v', f'{VOL}:/var/lib/hangar', '-v', f'{secrets_pile}:/etc/hangar/secrets:ro']
    for k, v in env.items():
        args += ['-e', f'{k}={v}']
    docker(*args, image)
    conf = ('events {} http { server { listen 8080; client_max_body_size 1m; location / { '
            'proxy_pass http://serveur:8080; proxy_set_header Host $http_host; proxy_read_timeout 120s; } } }')
    # nginx résout « serveur » au démarrage : le relais est branché sur les deux réseaux avant d'être lancé.
    docker('create', '--name', RELAIS, '--network', RES_EXP, '-p', '127.0.0.1::8080', 'nginx:1.28.0',
           'sh', '-c', f"printf '%s' '{conf}' > /etc/nginx/nginx.conf && exec nginx -g 'daemon off;'")
    docker('network', 'connect', RES_INT, RELAIS)
    docker('start', RELAIS)
    port = docker('port', RELAIS, '8080/tcp').splitlines()[0].rsplit(':', 1)[1]
    return f'http://127.0.0.1:{port}'


def demonter():
    for c in (RELAIS, SRV, PG):
        docker('rm', '-f', '-v', c, verifier=False)
    for r in (RES_INT, RES_EXP):
        docker('network', 'rm', r, verifier=False)
    docker('volume', 'rm', VOL, verifier=False)


# ------------------------------------------------------------------------------------------------ appels
class Client:
    def __init__(self, base, auth=None):
        self.base, self.auth = base, auth
        self.pot = http.cookiejar.CookieJar()
        self.ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.pot))

    def xsrf(self):
        return next((c.value for c in self.pot if c.name == 'XSRF-TOKEN'), None)

    def appel(self, m, chemin, corps=None, xsrf=True):
        h = {'Accept': 'application/json'}
        if self.auth:
            h['Authorization'] = self.auth
        if corps is not None:
            h['Content-Type'] = 'application/json'
        if xsrf and m != 'GET' and self.xsrf():
            h['X-XSRF-TOKEN'] = self.xsrf()
        r = urllib.request.Request(self.base + '/api/v1' + chemin, method=m, headers=h,
                                   data=None if corps is None else json.dumps(corps).encode())
        try:
            rep = self.ouvreur.open(r, timeout=120); code = rep.status
        except urllib.error.HTTPError as e:
            rep = e; code = e.code
        brut = rep.read()
        try:
            return code, json.loads(brut) if brut else None
        except ValueError:
            return code, None


def basic(u, p):
    return 'Basic ' + base64.b64encode(f'{u}:{p}'.encode()).decode()


def champ(rep, nom='code'):
    """Code (ou message) de la première erreur de champ d'un problème 400."""
    try:
        return (rep.get('errors') or [{}])[0].get(nom)
    except AttributeError:
        return None


def etat_etape(etat, ident):
    return next((s['state'] for s in (etat or {}).get('steps') or [] if s['id'] == ident), None)


def derouler(base):
    anonyme = Client(base)
    # Démarrage (premier démarrage : migrations ; poste chargé).
    for _ in range(180):
        try:
            code, etat = anonyme.appel('GET', '/setup')
            if code == 200:
                break
        except Exception:
            pass
        time.sleep(5)
    else:
        verif('installation neuve : le serveur répond', 'pas de réponse en 900 s', 200); return
    print(f'INFO  installation neuve {NOM} : {base}', flush=True)

    # 1. Avant le jeton.
    verif('GET /setup sans session : required', (etat.get('required'), etat.get('session'), etat.get('deploymentMode')), (True, False, None))
    code, rep = anonyme.appel('GET', '/repositories')
    verif('avant la fin, le reste est refusé (GET /repositories)', (code, (rep or {}).get('code')), (503, 'setup.required'))
    code, rep = anonyme.appel('POST', '/session', {'username': 'admin', 'password': P})
    verif('avant la fin, aucune connexion (compte « admin »)', code in (401, 503), True)

    # 2. Le jeton (F-ADMIN-155, utilisé par l'étape).
    setup = Client(base)
    code, rep = setup.appel('POST', '/setup/session', {'token': 'x' + JETON[1:]})
    verif('jeton faux', (code, (rep or {}).get('code')), (401, 'setup.token.invalid'))
    code, etat = setup.appel('POST', '/setup/session', {'token': JETON})
    verif('jeton juste : session de setup', code, 200)
    verif('F-SOCLE-076 : mode vm donné par le déploiement', (etat or {}).get('deploymentMode'), 'vm')
    ids = [s['id'] for s in (etat or {}).get('steps') or []]
    verif('F-SOCLE-078 : étape « HTTPS certificate » offerte en vm, après « Public address »',
          ids[:2], ['public-address', 'https-certificate'])
    brouillon = ((etat or {}).get('draft') or {}).get('publicAddress') or {}
    verif('F-SOCLE-077 : adresse pré-remplie par l\'adresse détectée', brouillon.get('publicAddress'), base)
    certif = ((etat or {}).get('draft') or {}).get('httpsCertificate') or {}
    verif('F-SOCLE-078 : auto-signé par défaut', certif.get('mode'), 'self-signed')

    # 3. « Public address » (RG-SOCLE-134).
    code, rep = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': f'https://{HOTE}'}, xsrf=False)
    verif('public-address sans X-XSRF-TOKEN', code, 403)
    code, rep = setup.appel('PUT', '/setup/steps/https-certificate', {'mode': 'self-signed', 'certificate': None, 'privateKey': None})
    verif('certificat avant l\'adresse : 400 setup.step.invalid', (code, (rep or {}).get('code')), (400, 'setup.step.invalid'))
    code, rep = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': f'http://{HOTE}'})
    verif('http refusé en vm', (code, champ(rep), champ(rep, 'message')),
          (400, 'setup.public-address.https-required', 'Use an https:// address: Hangar is reached over HTTPS.'))
    code, rep = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': f'https://{HOTE}/?a=b'})
    verif('adresse avec ? refusée', (code, champ(rep), champ(rep, 'message')),
          (400, 'setup.public-address.query', 'Enter the address without ? or #.'))
    code, rep = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': ''})
    verif('adresse vide refusée', (code, champ(rep)), (400, 'value.required'))
    code, etat = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': f'https://{HOTE}/'})
    verif('adresse https acceptée, / final retiré',
          (code, (((etat or {}).get('draft') or {}).get('publicAddress') or {}).get('publicAddress'), etat_etape(etat, 'public-address')),
          (200, f'https://{HOTE}', 'valid'))

    # 4. « HTTPS certificate » (RG-SOCLE-135, RG-SOCLE-136).
    def televerser(cert, cle_pem):
        return setup.appel('PUT', '/setup/steps/https-certificate', {'mode': 'upload', 'certificate': cert, 'privateKey': cle_pem})
    code, rep = televerser('not a certificate', pem_cle(K1))
    verif('pas PEM', (code, champ(rep), champ(rep, 'message')), (400, 'socle.certificate.not-pem', 'This is not a PEM certificate.'))
    code, rep = televerser(CERT_BON, '-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----\n')
    verif('clé illisible', (code, champ(rep)), (400, 'socle.certificate.key-unsupported'))
    code, rep = televerser(CERT_BON, pem_cle(K2))
    verif('clé qui ne correspond pas', (code, champ(rep), champ(rep, 'message')),
          (400, 'socle.certificate.key-mismatch', 'The private key does not match the certificate.'))
    code, rep = televerser(CERT_EXPIRE, pem_cle(K1))
    verif('certificat expiré', (code, champ(rep), champ(rep, 'message')), (400, 'socle.certificate.expired', 'The certificate has expired.'))
    code, rep = televerser(CERT_AUTRE, pem_cle(K1))
    verif('hôte non couvert', (code, champ(rep), champ(rep, 'message')),
          (400, 'socle.certificate.host-not-covered', f'The certificate does not cover {HOTE}.'))
    code, etat = televerser(CERT_BON, pem_cle(K1))
    texte = json.dumps(etat or {})
    certif = ((etat or {}).get('draft') or {}).get('httpsCertificate') or {}
    verif('certificat téléversé accepté', (code, certif.get('mode'), certif.get('privateKeySet'), etat_etape(etat, 'https-certificate')),
          (200, 'upload', True, 'valid'))
    verif('la clé privée n\'est jamais rendue', 'PRIVATE KEY' in texte, False)
    code, etat = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': 'https://other.example.org'})
    verif('changer l\'adresse remet le certificat à revalider', (code, etat_etape(etat, 'https-certificate')), (200, 'to-revalidate'))
    code, etat = setup.appel('PUT', '/setup/steps/public-address', {'publicAddress': f'https://{HOTE}'})
    code, etat = setup.appel('PUT', '/setup/steps/https-certificate', {'mode': 'self-signed', 'certificate': None, 'privateKey': None})
    verif('auto-signé temporaire retenu', (code, etat_etape(etat, 'https-certificate')), (200, 'valid'))

    # 5. Les autres étapes (valeurs de la démonstration ; administrateur nominatif tiré ici).
    remplacements = {'${HANGAR_DEMO_UTILISATEUR}': ADMIN_ID, '${HANGAR_DEMO_MOT_DE_PASSE}': ADMIN_MDP,
                     '${HANGAR_DEMO_ADRESSE_PUBLIQUE}': f'https://{HOTE}'}

    def remplacer(v):
        if isinstance(v, dict):
            return {k: remplacer(x) for k, x in v.items()}
        if isinstance(v, list):
            return [remplacer(x) for x in v]
        if isinstance(v, str):
            for a, b in remplacements.items():
                v = v.replace(a, b)
        return v
    bloc = json.load(open(SCENARIO_DEMO))['setup']['etapes']
    for e in bloc:
        # Les étapes de SOCLE sont jouées ci-dessus ; une lecture seule d'un autre module (GET encryption-key) n'est
        # pas nécessaire à la fin et relève de la preuve de son module.
        if e['etape'] in ('public-address', 'https-certificate') or e['methode'] == 'GET':
            continue
        code, rep = setup.appel(e['methode'], e['chemin'].removeprefix('/api/v1'), remplacer(e['corps']) if 'corps' in e else None)
        verif(f'étape {e["etape"]} ({e["methode"]})', code if code in e['attendu'] else f'{code} {(rep or {}).get("code")} {(rep or {}).get("step")} {champ(rep)}', e['attendu'][0])

    # 6. La fin.
    code, rep = setup.appel('POST', '/setup/finish')
    verif('fin du setup', code if code == 200 else f'{code} {(rep or {}).get("code")} étape {(rep or {}).get("step")}', 200)
    if code != 200:
        return
    for _ in range(10):
        c, e = anonyme.appel('GET', '/setup')
        if c == 200 and e.get('required') is False:
            break
        time.sleep(1)
    verif('après la fin : required false', e.get('required'), False)
    code, rep = Client(base).appel('POST', '/setup/session', {'token': JETON})
    verif('jeton invalidé', (code, (rep or {}).get('code')), (409, 'setup.finished'))
    code, rep = Client(base).appel('POST', '/session', {'username': 'admin', 'password': P})
    verif('aucun compte « admin » par défaut', code, 401)
    adm = Client(base, basic(ADMIN_ID, ADMIN_MDP))
    code, rep = adm.appel('GET', '/security/users?q=admin')
    verif('aucun compte local dont l\'identifiant commence par « admin »', (code, (rep or {}).get('items')), (200, []))
    code, rep = adm.appel('GET', '/security/users?size=100')
    noms = sorted(u.get('userId') for u in (rep or {}).get('items') or [] if u.get('userId') != 'anonymous')
    verif('comptes locaux : le seul administrateur nommé (hors « anonymous »)', (code, noms), (200, [ADMIN_ID]))
    code, rep = adm.appel('GET', '/capabilities?q=Public')
    verif('F-SOCLE-077 : capacité « Public address » avec l\'adresse retenue', (code, f'https://{HOTE}' in json.dumps(rep or {})), (200, True))

    # 7. Certificat posé (RG-SOCLE-137) et API (RG-SOCLE-138).
    ls = subprocess.run(['docker', 'exec', SRV, 'sh', '-c', 'cd /var/lib/hangar/tls && stat -c "%n %a" certificate.pem private-key.pem temporary'],
                        capture_output=True, text=True).stdout.split()
    verif('F-SOCLE-078 : tls/ : certificat, clé 600, temporaire', ls, ['certificate.pem', '644', 'private-key.pem', '600', 'temporary', '644'])
    code, c = adm.appel('GET', '/system/https-certificate')
    duree = None
    if code == 200:
        duree = (datetime.datetime.fromisoformat(c['notAfter'].replace('Z', '+00:00'))
                 - datetime.datetime.fromisoformat(c['notBefore'].replace('Z', '+00:00'))).days
    verif('F-SOCLE-078 : auto-signé de 30 jours pour l\'hôte, temporaire',
          (code, (c or {}).get('names'), (c or {}).get('selfSigned'), (c or {}).get('temporary'), duree),
          (200, [HOTE], True, True, 30))

    def sante():
        _, inst = adm.appel('GET', '/system-information/instances')
        i = ((inst or {}).get('items') or [{}])[0].get('id')
        _, s = adm.appel('GET', f'/health/{i}')
        return next(((x['healthy'], x['message']) for x in (s or {}).get('checks') or [] if x['name'] == 'HTTPS certificate'), None)
    verif('F-SOCLE-079 : contrôle d\'état, auto-signé temporaire', sante(), (False, 'A temporary self-signed certificate is in use. Replace it.'))
    code, rep = adm.appel('PUT', '/system/https-certificate', {'certificate': CERT_AUTRE, 'privateKey': pem_cle(K1)})
    verif('F-SOCLE-079 : remplacement refusé (hôte non couvert)', (code, champ(rep)), (400, 'socle.certificate.host-not-covered'))
    code, c2 = adm.appel('GET', '/system/https-certificate')
    verif('refusé : le certificat en service reste', (c2 or {}).get('notAfter'), (c or {}).get('notAfter'))
    code, c = adm.appel('PUT', '/system/https-certificate', {'certificate': CERT_SIGNE, 'privateKey': pem_cle(K2)})
    verif('F-SOCLE-079 : remplacement accepté (autorité d\'essai)',
          (code, (c or {}).get('selfSigned'), (c or {}).get('temporary'), 'Example Test CA' in str((c or {}).get('issuer'))), (200, False, False, True))
    present = subprocess.run(['docker', 'exec', SRV, 'test', '-e', '/var/lib/hangar/tls/temporary']).returncode == 0
    verif('marque « temporary » retirée', present, False)
    attendu = (True, 'The HTTPS certificate is valid until ' + (c or {}).get('notAfter', '')[:10] + '.')
    verif('F-SOCLE-079 : contrôle d\'état, certificat valable', sante(), attendu)
    code, c = adm.appel('POST', '/system/https-certificate/self-signed')
    verif('F-SOCLE-079 : nouvel auto-signé temporaire', (code, (c or {}).get('selfSigned'), (c or {}).get('temporary')), (200, True, True))
    # Lecteur sans droit complet : il lit, il ne remplace pas (x-droit settings:read / *). Compte de lecture créé par l'API.
    code, _ = adm.appel('POST', '/security/roles', {'id': f'lecteur-{U}', 'name': f'lecteur-{U}', 'description': 'preuve',
                                                     'source': 'local', 'privileges': ['hangar-settings-read'], 'roles': []})
    mdp_l = secrets.token_urlsafe(18)
    code2, _ = adm.appel('POST', '/security/local-users', {'userId': f'lecteur-{U}', 'firstName': 'Reader', 'lastName': 'Proof',
                                                      'email': f'lecteur-{U}@example.org', 'password': mdp_l,
                                                      'status': 'active', 'roles': [f'lecteur-{U}']})
    if code in (200, 201) and code2 in (200, 201):
        lect = Client(base, basic(f'lecteur-{U}', mdp_l))
        verif('lecteur : GET permis', lect.appel('GET', '/system/https-certificate')[0], 200)
        verif('lecteur : auto-signé refusé', lect.appel('POST', '/system/https-certificate/self-signed')[0], 403)
    else:
        print(f'INFO  compte de lecture non créé ({code}, {code2}) : droit non joué', flush=True)


def main():
    try:
        base = monter()
        derouler(base)
    except Exception as x:
        verif('scénario', f'{type(x).__name__}: {x}', 'sans erreur')
    finally:
        if ko:
            journal = subprocess.run(['docker', 'logs', SRV], capture_output=True, text=True)
            lignes = [l for l in (journal.stdout + journal.stderr).splitlines() if JETON not in l and 'token' not in l.lower()]
            causes = [l for l in lignes if ' ERROR ' in l or 'Caused by' in l or l.startswith(('java.', 'be.', 'org.'))]
            print('INFO  erreurs du journal du serveur :\n' + '\n'.join(causes[-15:]), flush=True)
        demonter()
    print(f'{ok} OK, {ko} en échec', flush=True)
    sys.exit(1 if ko else 0)


if __name__ == '__main__':
    main()
