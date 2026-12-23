"""Rattrapage F (STOCKAGE, F-STOCKAGE-052 ; RG-STOCKAGE-110, RG-SECURITE-122, RG-SECURITE-123).
python3 chiffrement-rf.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Un stockage S3 est créé avec la clé secrète du MinIO de la pile ; il démarre (« running » : la clé a été relue et
déchiffrée par l'instance) et l'autre instance le sert aussi. Ni cette clé ni le mot de passe de l'administrateur
n'apparaissent en clair dans la base : un export complet de PostgreSQL (pg_dump, données comprises) ne les contient pas.
La configuration du stockage ne garde qu'une référence au secret. Le stockage est supprimé à la fin.
Rien n'est affiché des valeurs secrètes.
"""
import base64, json, os, subprocess, sys, time, urllib.request, urllib.error, uuid


# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument (même règle que securite-rf.py).
def compte_admin(mdp):
    """(nom, mot de passe) de l'administrateur de la pile."""
    def lire(cle):
        v = os.environ.get(cle)
        if v:
            return v
        racine = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..')
        for nom in ('.env', '.env.example'):
            try:
                for ligne in open(os.path.join(racine, nom), encoding='utf-8'):
                    if ligne.startswith(cle + '='):
                        return ligne.split('=', 1)[1].strip()
            except OSError:
                pass
        return None
    nom, secret = lire('HANGAR_DEMO_UTILISATEUR'), lire('HANGAR_DEMO_MOT_DE_PASSE')
    return (nom, secret) if nom and secret else ('admin', mdp)


BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
ok = ko = 0
basic = {'Authorization': 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode(), 'Accept': 'application/json'}


def env(cle, defaut):
    chemin = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '.env')
    try:
        for ligne in open(chemin, encoding='utf-8'):
            if ligne.startswith(cle + '='):
                return ligne.split('=', 1)[1].strip() or defaut
    except OSError:
        pass
    return defaut


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def req(m, path, body=None):
    h = dict(basic)
    data = None
    if body is not None:
        data = json.dumps(body).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + path, data=data, method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=60); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    except Exception:
        return 0, {}
    t = resp.read().decode(errors='replace')
    try:
        return code, json.loads(t) if t else {}
    except ValueError:
        return code, {}


cle, secret = env('HANGAR_S3_ACCESS_KEY', ''), env('HANGAR_S3_SECRET_KEY', '')
if not verifie(len(secret) >= 8 and len(P) >= 8, 'clé secrète S3 et mot de passe de l\'administrateur lus dans .env'):
    sys.exit(1)
nom = 'x002-chiffre-' + uuid.uuid4().hex[:8]
c, r = req('POST', '/api/v1/storages', {'kind': 's3', 'name': nom, 'usageAlert': None, 's3': {
    'region': 'DEFAULT', 'bucket': 'preuve-s3', 'prefix': nom,
    'credentials': {'accessKeyId': cle, 'secretAccessKey': secret},
    'connection': {'address': 'http://minio:9000', 'pathStyle': True}}})
verifie(c == 201, f'stockage S3 {nom} créé ({c})')
try:
    etats = set()
    for _ in range(6):  # tourniquet : chaque instance relit et déchiffre la clé
        etats.add(req('GET', f'/api/v1/storages/{nom}')[1].get('status'))
        time.sleep(0.5)
    verifie(etats == {'running'}, f'stockage « running » sur les instances qui répondent ({sorted(map(str, etats))})')
    vu = req('GET', f'/api/v1/storages/{nom}')[1]
    verifie(secret not in json.dumps(vu), 'la clé secrète n\'est pas rendue par l\'API')
    dump = subprocess.run(['docker', 'exec', f'{PROJET}-postgres-1', 'pg_dump', '-U', env('HANGAR_DB_USER', 'hangar'),
                           env('HANGAR_DB_NAME', 'hangar')], capture_output=True)
    texte = dump.stdout
    verifie(dump.returncode == 0 and len(texte) > 10000, f'export complet de la base ({len(texte)} octets)')
    verifie(nom.encode() in texte, 'le stockage est bien dans l\'export')
    verifie(secret.encode() not in texte, 'clé secrète S3 absente en clair de la base (RG-STOCKAGE-110)')
    verifie(P.encode() not in texte, 'mot de passe de l\'administrateur absent en clair de la base')
finally:
    for _ in range(20):
        if req('DELETE', f'/api/v1/storages/{nom}')[0] in (204, 404):
            break
        time.sleep(0.5)
print(f'chiffrement-rf : {ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
