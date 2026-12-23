"""F-SECURITE-031, export et import des certificats de confiance (RG-SECURITE-106 ; F-ADMIN-090, F-ADMIN-092, RG-ADMIN-072).
L'import n'a pas d'opération : il est fait au démarrage d'une instance, depuis <données>/db/security.json du volume partagé ;
d'où ce scénario, joué comme ceux de Q-TRAITEMENTS-007 (fichier <preuves>/F-SECURITE-031/scenario), depuis l'hôte :
python3 aller-retour.py <base> <mot de passe admin> <projet>.

- un certificat fictif (preuve-securite.example.org, RFC 2606) est approuvé ;
- support ZIP, case « Security configuration » seule : work/db/security.json porte trusted_certificates, avec son alias
  (l'empreinte) et son PEM ;
- le certificat est retiré (404) ; ce security.json, tel quel, est posé dans <données>/db/ ; backend-2 redémarre : au
  démarrage, le certificat est réenregistré (lu par les deux instances, par le répartiteur) et le fichier est supprimé ;
- certificat retiré à la fin, quoi qu'il arrive. Code 0 si tout passe ; mot de passe jamais affiché.
"""
import base64, io, json, os, pathlib, subprocess, sys, time, urllib.error, urllib.request, zipfile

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
ADMIN = 'Basic ' + base64.b64encode(':'.join(compte_admin(P)).encode()).decode()
PEM = "-----BEGIN CERTIFICATE-----\nMIIB6TCCAY+gAwIBAgIUO2Ov3yBovG8xiIDykCbz0+5KH1swCgYIKoZIzj0EAwIw\nSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUub3JnMRAwDgYDVQQK\nDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMB4XDTI2MTIyMDIzNDE1MFoXDTM2\nMTIxNzIzNDE1MFowSjEkMCIGA1UEAwwbcHJldXZlLXNlY3VyaXRlLmV4YW1wbGUu\nb3JnMRAwDgYDVQQKDAdFeGFtcGxlMRAwDgYDVQQLDAdQcmV1dmVzMFkwEwYHKoZI\nzj0CAQYIKoZIzj0DAQcDQgAEAJRFgjitjN3LEI7s6twPZmIoGp2avL552BITrQgN\nUnP14Ij+Ur4ptkUJkSzdK0jOWqfb2xOv2+nFzYMVZuYAcqNTMFEwHQYDVR0OBBYE\nFAOdKrqYF41izepMTE6uSqaSQNLLMB8GA1UdIwQYMBaAFAOdKrqYF41izepMTE6u\nSqaSQNLLMA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIgEYDgZ0BZ\nYPJaM/jUpZJbXfYrpQU5OM9I6je4aqSvx7ICIQCgaVaOw/tIuikaL7dg4QxWJeD/\nX8yRWTVbfRoCg6h23w==\n-----END CERTIFICATE-----\n"
ID = 'c420363a97f93d0a7922522a784c65dbdec032a9'
B2 = f'{PROJET}-backend-2-1'
FICHIER = '/var/lib/hangar/db/security.json'
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu}, attendu {attendu}', flush=True)


def api(m, path, body=None, brut=False):
    h = {'Authorization': ADMIN, 'Accept': 'application/zip' if brut else 'application/json'}
    if body is not None:
        h['Content-Type'] = 'application/json'
    r = urllib.request.Request(BASE + '/api/v1' + path, data=None if body is None else json.dumps(body).encode(), method=m, headers=h)
    try:
        resp = urllib.request.urlopen(r, timeout=180); code = resp.status
    except urllib.error.HTTPError as e:
        resp = e; code = e.code
    txt = resp.read()
    if brut:
        return code, txt
    try:
        return code, json.loads(txt or b'{}')
    except ValueError:
        return code, {}


def sain(b):
    return subprocess.run(['docker', 'exec', f'{PROJET}-repartiteur-1', 'curl', '-sf', f'http://{b}:8080/actuator/health'],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


api('DELETE', f'/security/certificates/{ID}')
try:
    verif('certificat fictif approuvé', api('POST', '/security/certificates', {'pem': PEM})[0], 201)
    rien = dict(systemInformation=False, threadDump=False, configuration=False, security=True, logs=False, taskLogs=False,
                auditLogs=False, metrics=False, jmx=False)
    c, zip_octets = api('POST', '/support-zips/now', rien, brut=True)
    verif('support ZIP, sécurité seule', c, 200)
    with zipfile.ZipFile(io.BytesIO(zip_octets)) as z:
        nom = next(n for n in z.namelist() if n.endswith('/work/db/security.json'))
        exporte = z.read(nom)
    s = json.loads(exporte)
    ligne = next((l for l in s.get('trusted_certificates', []) if l.get('alias') == ID), None)
    verif('security.json : le certificat exporté (alias = empreinte, PEM)',
          (ligne is not None, (ligne or {}).get('pem', '').strip() == PEM.strip()), (True, True))

    verif('certificat retiré', api('DELETE', f'/security/certificates/{ID}')[0], 204)
    verif('certificat absent', api('GET', f'/security/certificates/{ID}')[0], 404)
    r = subprocess.run(['docker', 'exec', '-i', B2, 'sh', '-c', f'mkdir -p /var/lib/hangar/db && cat > {FICHIER}'], input=exporte,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    verif('security.json exporté posé dans <données>/db/', r.returncode, 0)
    subprocess.run(['docker', 'restart', B2], check=True, stdout=subprocess.DEVNULL)
    limite = time.time() + 300
    while not sain('backend-2') and time.time() < limite:
        time.sleep(3)
    verif('backend-2 redémarré', sain('backend-2'), True)
    for i in (1, 2):  # par le répartiteur, sans affinité : les deux instances
        verif(f'certificat réenregistré au démarrage (lecture {i})', api('GET', f'/security/certificates/{ID}')[0], 200)
    verif('fichier d\'import supprimé après l\'import',
          subprocess.run(['docker', 'exec', B2, 'test', '-e', FICHIER]).returncode != 0, True)
finally:
    subprocess.run(['docker', 'exec', B2, 'rm', '-f', FICHIER], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    api('DELETE', f'/security/certificates/{ID}')

print(f'aller-retour : {ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
