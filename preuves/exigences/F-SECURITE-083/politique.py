"""F-SECURITE-083, politique de mot de passe (RG-SECURITE-055) : le paramètre n'est lu qu'au démarrage d'une instance
(hangar.securite.politique-mot-de-passe et -message, variables HANGAR_PASSWORD_POLICY et
HANGAR_PASSWORD_POLICY_MESSAGE), et la pile de démonstration n'en pose aucune : d'où ce scénario, joué comme ceux
de Q-TRAITEMENTS-007 (fichier <preuves>/F-SECURITE-083/scenario).

python3 politique.py <base> <mot de passe admin> <projet>, depuis l'hôte, dans le dépôt hangar-deploiement de la pile :
- backend-2 est relancé avec une politique (« [0-9]{2} » : deux chiffres qui se suivent, n'importe où dans le mot de passe,
  comme l'origine qui cherche l'expression, RG-SECURITE-055) et un message propre (docker compose, fichier
  de surcharge temporaire, sans reconstruire) ; backend-1 reste sans politique ;
- appelés directement sur le réseau interne (conteneur Python, mots de passe passés par l'environnement, jamais affichés) :
  backend-2 refuse la création d'un utilisateur dont le mot de passe ne suit pas la politique (400, champ password, code
  securite.password.policy, le message réglé), accepte un mot de passe conforme (201), refuse le changement vers un mot de
  passe non conforme et accepte un changement conforme (204) ; « abc12xyz », dont seule une partie correspond, est
  accepté ; backend-1, sans politique du déploiement, accepte un mot de passe sans chiffres (celle du setup, s'il y en a
  une, est suivie : RG-SECURITE-152) ;
- backend-2 est toujours relancé avec sa configuration d'origine, utilisateurs d'essai supprimés.
Code 0 si tout passe.
"""
import base64, json, os, pathlib, subprocess, sys, tempfile, time, urllib.error, urllib.request

IMAGE = 'python:3.12-slim'
# L'origine cherche l'expression dans le mot de passe (Pattern.asPredicate : il suffit qu'une partie y corresponde) ;
# « [0-9]{2} » : deux chiffres qui se suivent, n'importe où.
POLITIQUE = '[0-9]{2}'
MESSAGE = 'Include two digits in a row.'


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


def hote(base, mdp, projet):
    depl = pathlib.Path(__file__).resolve().parents[3]
    env_fichier = depl / '.env' if (depl / '.env').is_file() else depl / '.env.example'
    base_cmd = ['docker', 'compose', '--project-directory', str(depl), '-f', str(depl / 'docker-compose.yml')]
    fin = ['--env-file', str(env_fichier), '-p', projet]

    def relancer(surcharge):
        fichiers = ['-f', surcharge] if surcharge else []
        subprocess.run(base_cmd + fichiers + fin + ['up', '-d', '--no-deps', '--no-build', 'backend-2'], check=True,
                       stdout=subprocess.DEVNULL)
        limite = time.time() + 300
        while time.time() < limite:
            r = subprocess.run(['docker', 'exec', f'{projet}-repartiteur-1', 'curl', '-sf', 'http://backend-2:8080/actuator/health'],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if r.returncode == 0:
                return True
            time.sleep(3)
        return False

    with tempfile.NamedTemporaryFile('w', suffix='.yml', delete=False) as f:
        f.write('services:\n  backend-2:\n    environment:\n'
                f"      HANGAR_PASSWORD_POLICY: '{POLITIQUE}'\n"
                f"      HANGAR_PASSWORD_POLICY_MESSAGE: '{MESSAGE}'\n")
        surcharge = f.name
    code = 1
    try:
        if not relancer(surcharge):
            print('ECHEC backend-2 ne démarre pas avec la politique')
            return 1
        print('OK    backend-2 relancé avec une politique de mot de passe')
        nom, secret = compte_admin(mdp)
        env = dict(os.environ, HANGAR_P83_ADMIN=secret, HANGAR_P83_COMPTE=nom)
        r = subprocess.run(['docker', 'run', '--rm', '--network', f'{projet}_interne', '-e', 'HANGAR_P83_ADMIN', '-e', 'HANGAR_P83_COMPTE',
                            '-v', f'{pathlib.Path(__file__).resolve().parent}:/x:ro', IMAGE, 'python', '-u', '-I',
                            '/x/politique.py', '--interne'], env=env)
        code = r.returncode
    finally:
        os.unlink(surcharge)
        if relancer(None):
            print('OK    backend-2 relancé avec sa configuration d\'origine (sans politique)')
        else:
            print('ECHEC backend-2 ne revient pas sans la politique'); code = 1
    return code


if len(sys.argv) == 4:
    sys.exit(hote(*sys.argv[1:]))
if sys.argv[1:] != ['--interne']:
    sys.exit('usage : politique.py <base> <mot de passe admin> <projet>')

API = {1: 'http://backend-1:8080/api/v1', 2: 'http://backend-2:8080/api/v1'}
P = os.environ['HANGAR_P83_ADMIN']
COMPTE = os.environ.get('HANGAR_P83_COMPTE') or 'admin'
ADMIN = 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()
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


def utilisateur(uid, mdp):
    return {'userId': uid, 'firstName': 'Essai', 'lastName': 'Politique', 'email': f'{uid}@example.org', 'status': 'active',
            'password': mdp, 'roles': ['demo-dev']}


def erreur(js):
    e = (js.get('errors') or [{}])[0]
    return e.get('field'), e.get('code'), e.get('message')


suffixe = str(int(time.time()))
u2, u1 = f'p83-b2-{suffixe}', f'p83-b1-{suffixe}'
try:
    c, js = api(2, 'POST', '/security/local-users', utilisateur(u2, 'court'))
    verif('backend-2, création, « court » refusé', (c, erreur(js)), (400, ('password', 'securite.password.policy', MESSAGE)))
    verif('backend-2, création, « abc12xyz » accepté (une partie suffit)', api(2, 'POST', '/security/local-users', utilisateur(u2, 'abc12xyz'))[0], 201)

    c, js = api(2, 'POST', '/ui/password-confirmations', {'username': COMPTE, 'password': P})
    verif('ticket de reconfirmation', c, 201)
    c, js = api(2, 'PUT', f'/security/local-users/{u2}/password', {'password': 'a1b2c3', 'ticket': js.get('ticket')})
    verif('backend-2, changement vers « a1b2c3 » refusé', (c, erreur(js)), (400, ('password', 'securite.password.policy', MESSAGE)))
    c, js = api(2, 'POST', '/ui/password-confirmations', {'username': COMPTE, 'password': P})
    c, js = api(2, 'PUT', f'/security/local-users/{u2}/password', {'password': 'x99y', 'ticket': js.get('ticket')})
    verif('backend-2, changement vers « x99y » accepté', c, 204)

    # Sans chiffres, mais assez long pour la politique choisie au setup d'une pile neuve (X-014, RG-SECURITE-152 : 8
    # caractères au moins pour la démonstration) : seule l'expression de backend-2 le refuserait.
    verif('backend-1 (sans politique du déploiement), création, « sans-chiffres » accepté',
          api(1, 'POST', '/security/local-users', utilisateur(u1, 'sans-chiffres'))[0], 201)
finally:
    for i, u in ((2, u2), (1, u1)):
        api(i, 'DELETE', f'/security/users/local/{u}')

print(f'politique : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
