"""Rattrapage F, SECURITE, cas C97 (F-SECURITE-042 ; RG-SECURITE-111, 091 ; Q-SECURITE-011) : l'annuaire de la pile arrêté
pendant qu'une personne de l'annuaire est connectée. Joué depuis l'hôte, par le répartiteur (les deux instances servent),
comme un scénario D-028 : il faut arrêter un conteneur de la pile, ce qu'aucune preuve Hurl ne peut faire.
python3 securite-rf.py <base> <mot de passe admin> <projet>. Code 0 si tout passe. Mots de passe jamais affichés.
Mot de passe des personnes de l'annuaire : HANGAR_DEMO_LDAP_MOT_DE_PASSE (environnement), sinon le .env de ce dépôt, sinon
.env.example.

- ldapuser (groupe ldap-developers) ouvre une session ; l'OpenLDAP de la pile est arrêté (docker stop) ;
- pendant la garde (2 min depuis la lecture de ses groupes, RG-SECURITE-091) : sa session continue, avec ses droits ;
- garde passée (2 min 30) : session fermée (plus connectée, 401 sur une opération protégée), Basic refusé (401) ;
  l'administrateur local se connecte et lit les royaumes (comptes locaux intacts) ;
- annuaire relancé : ldapuser se reconnecte et retrouve ses droits (demo-deploy du rôle ldap-developers).
L'annuaire est relancé quoi qu'il arrive.
"""
import base64, json, os, pathlib, subprocess, sys, time, urllib.error, urllib.request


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

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
GARDE = 120  # hangar.securite.ldap.cache-ttl par défaut (2 min)
ok = ko = 0


def mot_de_passe_ldap():
    v = os.environ.get('HANGAR_DEMO_LDAP_MOT_DE_PASSE')
    if v:
        return v
    racine = pathlib.Path(__file__).resolve().parents[3]
    for f in (racine / '.env', racine / '.env.example'):
        if f.is_file():
            for ligne in f.read_text(encoding='utf-8').splitlines():
                if ligne.startswith('HANGAR_DEMO_LDAP_MOT_DE_PASSE='):
                    return ligne.split('=', 1)[1].strip()
    sys.exit('mot de passe des personnes de l\'annuaire introuvable')


LDAPMDP = mot_de_passe_ldap()


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)


class Session:
    def __init__(self):
        self.cookies = {}

    def req(self, m, path, body=None, auth=None):
        h = {'Accept': 'application/json'}
        if self.cookies:
            h['Cookie'] = '; '.join(f'{k}={v}' for k, v in self.cookies.items())
            if 'XSRF-TOKEN' in self.cookies:
                h['X-XSRF-TOKEN'] = self.cookies['XSRF-TOKEN']
        if auth:
            h['Authorization'] = 'Basic ' + base64.b64encode(f'{auth[0]}:{auth[1]}'.encode()).decode()
        data = None
        if body is not None:
            data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
        r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
        try:
            resp = urllib.request.urlopen(r, timeout=40); code = resp.status
        except urllib.error.HTTPError as e:
            resp = e; code = e.code
        for c in resp.headers.get_all('Set-Cookie') or []:
            k, v = c.split(';')[0].split('=', 1)
            if v:
                self.cookies[k] = v
            else:
                self.cookies.pop(k, None)
        txt = resp.read().decode(errors='replace')
        try:
            js = json.loads(txt) if txt else {}
        except ValueError:
            js = {}
        return code, js

    def connecter(self, u, p):
        self.req('GET', '/api/v1/session')
        return self.req('POST', '/api/v1/session', {'username': u, 'password': p})


def annuaire(action):
    r = subprocess.run(['docker', action, f'{PROJET}-openldap-1'], capture_output=True, text=True)
    return r.returncode == 0


admin = Session()
code, s = admin.connecter(COMPTE, P)
verifie(code == 200 and s.get('administrator') is True, f'administrateur connecté ({code})')
code, r = admin.req('GET', '/api/v1/security/realms')
verifie(code == 200 and 'ldap' in r.get('active', []), f'royaume ldap en usage ({r.get("active")})')

try:
    ldap = Session()
    code, s = ldap.connecter('ldapuser', LDAPMDP)
    t_lecture = time.monotonic()
    verifie(code == 200 and s.get('userId') == 'ldapuser', f'ldapuser connecté par l\'annuaire ({code})')
    droits = set(s.get('privileges') or [])
    verifie(bool(droits) and '*' not in droits, f'ldapuser a les droits de son groupe ({len(droits)} privilèges)')

    verifie(annuaire('stop'), 'annuaire de la pile arrêté (docker stop)')
    t_arret = time.monotonic()
    # Pendant la garde : la session continue, avec les mêmes droits (requêtes réparties sur les deux instances).
    pendant = []
    while time.monotonic() - t_arret < 60 and time.monotonic() - t_lecture < GARDE - 15:
        code, s = ldap.req('GET', '/api/v1/session')
        pendant.append((code, s.get('authenticated'), set(s.get('privileges') or []) == droits))
        time.sleep(5)
    verifie(len(pendant) >= 4 and all(p == (200, True, True) for p in pendant),
            f'pendant la garde, annuaire arrêté : {len(pendant)} requêtes, session et droits gardés ({set(pendant)})')

    # Garde passée.
    reste = GARDE + 30 - (time.monotonic() - t_lecture)
    if reste > 0:
        time.sleep(reste)
    code, s = ldap.req('GET', '/api/v1/session')
    verifie(code == 200 and s.get('authenticated') is False, f'garde passée : session fermée ({code}, {s.get("authenticated")})')
    code, _ = ldap.req('GET', '/api/v1/security/user-sources')
    verifie(code == 401, f'garde passée : opération protégée par la session refusée ({code})')
    code, _ = Session().req('GET', '/api/v1/security/user-sources', auth=('ldapuser', LDAPMDP))
    verifie(code == 401, f'garde passée : Basic de ldapuser refusé ({code})')
    local = Session()
    code, s = local.connecter(COMPTE, P)
    verifie(code == 200 and s.get('administrator') is True, f'annuaire arrêté : administrateur local connecté ({code})')
    code, _ = local.req('GET', '/api/v1/security/realms')
    verifie(code == 200, f'annuaire arrêté : administrateur local lit les royaumes ({code})')
finally:
    relance = annuaire('start')
verifie(relance, 'annuaire de la pile relancé (docker start)')

# Retour de l'annuaire : ldapuser se reconnecte (l'annuaire a pu être mis de côté après des échecs : jusqu'à 6 min).
fin = time.monotonic() + 400
code, s = 0, {}
time.sleep(10)
while time.monotonic() < fin:
    retour = Session()
    code, s = retour.connecter('ldapuser', LDAPMDP)
    if code == 200:
        break
    time.sleep(15)
verifie(code == 200 and s.get('userId') == 'ldapuser', f'annuaire relancé : ldapuser reconnecté ({code})')
verifie(set(s.get('privileges') or []) == droits, 'annuaire relancé : ldapuser a retrouvé ses droits')
print(f'{ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
