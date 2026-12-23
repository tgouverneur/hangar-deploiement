"""X-002, étape 7, SECURITE (F-SECURITE-029, F-SECURITE-028 ; RG-SECURITE-093, RG-SECURITE-103, RG-SECURITE-104 ; Q-COQUILLE-009) :
le magasin de confiance est partagé par la grappe et **chaque instance recrée son contexte TLS** quand il change. Observable
depuis que la pile a un serveur TLS d'essai (service serveur-tls : ldaps://serveur-tls:636, certificat autosigné tiré à
chaque démarrage, inconnu de la JVM), d'où ce scénario, qui appelle backend-1 et backend-2 directement :

- certificat LDAPS lu par l'instance 1 ; avant l'ajout, « vérifier la connexion » en ldaps avec la case du magasin est
  refusé par les deux instances ;
- ajouté sur l'instance 1 : l'instance 2 joint l'annuaire en 5 s au plus (D-009), l'instance 1 aussi ; sans la case,
  toujours refusé par les deux ;
- retiré sur l'instance 2 : les deux instances refusent de nouveau en 5 s au plus.

Lancé depuis l'hôte, comme un scénario D-028 : python3 securite-e7.py <base> <mot de passe admin> <projet> ; il se relance
dans un conteneur Python sur le réseau interne de la pile (<projet>_interne), mots de passe passés par l'environnement, jamais
affichés ni dans la ligne de commande. Mot de passe de lecture de l'annuaire : HANGAR_LDAP_LECTURE_MOT_DE_PASSE
(environnement, sinon le .env de ce dépôt, sinon .env.example). Code 0 si tout passe. Certificat retiré à la fin.
"""
import base64, json, os, pathlib, subprocess, sys, time, urllib.error, urllib.request

IMAGE = 'python:3.12-slim'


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


# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument.
def compte_admin(mdp):
    """(nom, mot de passe) de l'administrateur de la pile."""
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


if len(sys.argv) == 4:
    # Depuis l'hôte : relancé sur le réseau interne de la pile.
    _, _base, mdp, projet = sys.argv
    nom, secret = compte_admin(mdp)
    env = dict(os.environ, HANGAR_E7_ADMIN=secret, HANGAR_E7_COMPTE=nom, HANGAR_E7_LDAP=valeur_env('HANGAR_LDAP_LECTURE_MOT_DE_PASSE'))
    ici = pathlib.Path(__file__).resolve().parent
    r = subprocess.run(['docker', 'run', '--rm', '--network', f'{projet}_interne', '-e', 'HANGAR_E7_ADMIN', '-e', 'HANGAR_E7_COMPTE', '-e', 'HANGAR_E7_LDAP',
                        '-v', f'{ici}:/x:ro', IMAGE, 'python', '-u', '-I', '/x/securite-e7.py', '--interne'], env=env)
    sys.exit(r.returncode)

if sys.argv[1:] != ['--interne']:
    sys.exit('usage : securite-e7.py <base> <mot de passe admin> <projet>')

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
ADMIN = 'Basic ' + base64.b64encode(f"{os.environ.get('HANGAR_E7_COMPTE') or 'admin'}:{os.environ['HANGAR_E7_ADMIN']}".encode()).decode()
LDAP = os.environ['HANGAR_E7_LDAP']
ok = ko = 0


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


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})')
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}')


def attendre(lib, attendu, f, limite=5.0):
    t0 = time.time()
    while True:
        r = f()
        if r == attendu or time.time() - t0 >= limite:
            break
        time.sleep(0.2)
    verif(f'{lib} (en {time.time() - t0:.1f} s)', r, attendu)


def joint(i, magasin):
    """« Vérifier la connexion » d'un annuaire ldaps://serveur-tls:636 sur l'instance i ; vrai si l'annuaire est joint."""
    c, js = api(i, 'POST', '/security/ldap/verify-connection', {'serverId': None, 'connection': {
        'name': 'Proof directory', 'protocol': 'ldaps', 'host': 'serveur-tls', 'port': 636, 'useTrustStore': magasin,
        'searchBase': 'dc=example,dc=org', 'authScheme': 'simple', 'saslRealm': None,
        'authUsername': 'cn=readonly,dc=example,dc=org', 'connectionTimeoutSeconds': 10, 'retryDelaySeconds': 300,
        'maxIncidents': 3, 'authPassword': LDAP}})
    return js.get('success') if c == 200 else f'HTTP {c}'


c, apercu = api(1, 'POST', '/security/certificates/preview-server', {'host': 'ldaps://serveur-tls'})
verif('certificat de ldaps://serveur-tls lu (instance 1)', (c, apercu.get('subject', {}).get('organizationalUnit')), (200, 'LDAPS'))
ID, PEM = apercu.get('id'), apercu.get('pem')
if not ID:
    sys.exit('certificat illisible : arrêt')
api(1, 'DELETE', f'/security/certificates/{ID}')  # reste d'une passe interrompue
try:
    time.sleep(6)
    for i in (1, 2):
        verif(f'instance {i} : ldaps avec le magasin, certificat absent : refusé', joint(i, True), False)
        verif(f'instance {i} : ldaps sans le magasin : refusé', joint(i, False), False)

    verif('certificat LDAPS approuvé (instance 1)', api(1, 'POST', '/security/certificates', {'pem': PEM})[0], 201)
    attendre("instance 2 : ldaps avec le magasin, joint", True, lambda: joint(2, True))
    attendre("instance 1 : ldaps avec le magasin, joint", True, lambda: joint(1, True))
    for i in (1, 2):
        verif(f'instance {i} : ldaps sans le magasin : toujours refusé', joint(i, False), False)

    verif('certificat retiré (instance 2)', api(2, 'DELETE', f'/security/certificates/{ID}')[0], 204)
    attendre("instance 1 : ldaps avec le magasin, refusé de nouveau", False, lambda: joint(1, True))
    attendre("instance 2 : ldaps avec le magasin, refusé de nouveau", False, lambda: joint(2, True))
finally:
    api(1, 'DELETE', f'/security/certificates/{ID}')

print(f'securite-e7 : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
