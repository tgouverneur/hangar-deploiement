"""F-ADMIN-081 (RG-ADMIN-071, RG-ADMIN-064, RG-ADMIN-065) : support ZIP, journaux des jours précédents, sur une pile neuve.
Joué depuis l'hôte (marque « scenario » de rejouer-preuves.sh), par le répartiteur :
python3 journaux-veille.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Une pile neuve n'a pas encore de journal archivé (la rotation est quotidienne, à minuit UTC) : le scénario prépare lui-même,
dans le dossier des journaux de chaque instance (volume partagé, <données>/log/<nœud>/), des archives gzip datées comme
celles de logback : hangar, request et audit/audit de la veille (UTC), plus deux leurres, hangar de l'avant-veille et
outbound-request de la veille. Un fichier déjà présent (pile qui a tourné plus d'un jour) n'est ni remplacé ni retiré.
1. « archivedLogsDays » = 1 et aucune autre case : l'archive de l'instance qui répond ne contient que
   log/archived-logs/<base>-<date>.log.gz, bases hangar, request et audit/audit, dates d'aujourd'hui ou de la veille ;
   les trois de la veille y sont, chacun un gzip lisible, au contenu de celui du dossier ; aucun leurre.
2. « archivedLogsDays » = 0 (avec « logs ») : aucune entrée log/archived-logs/.
Les fichiers préparés sont retirés à la fin, quoi qu'il arrive.
"""
import base64, datetime, gzip, io, json, os, re, subprocess, sys, urllib.error, urllib.request, uuid, zipfile


# Compte administrateur de la pile (RG-SECURITE-151, X-014) : celui de la démonstration (.env : HANGAR_DEMO_UTILISATEUR,
# HANGAR_DEMO_MOT_DE_PASSE), qu'une pile neuve crée au setup ; une pile d'avant X-014 garde « admin » et le mot de passe
# donné en argument (même règle que stockage-rf.py, securite-rf.py).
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


BASE, P, PROJET = sys.argv[1].rstrip('/'), sys.argv[2], sys.argv[3]
COMPTE, P = compte_admin(P)
basic = {'Authorization': 'Basic ' + base64.b64encode(f'{COMPTE}:{P}'.encode()).decode()}
CONTENEUR = f'{PROJET}-backend-1-1'
DONNEES = '/var/lib/hangar'
NOEUDS = ('backend-1', 'backend-2')
RIEN = {'systemInformation': False, 'threadDump': False, 'configuration': False, 'security': False, 'logs': False,
        'taskLogs': False, 'auditLogs': False, 'metrics': False, 'jmx': False}
MARQUE = 'preuve F-ADMIN-081 ' + uuid.uuid4().hex[:8]
ok = ko = 0


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def jour(n):
    return (datetime.datetime.now(datetime.timezone.utc).date() - datetime.timedelta(days=n)).isoformat()


def shell(script, entree=None):
    return subprocess.run(['docker', 'exec', '-i', CONTENEUR, 'sh', '-c', script], input=entree, capture_output=True)


def archive(options):
    """Le support ZIP de l'instance qui répond : (nom de l'instance, {entrée sans le préfixe commun : octets})."""
    corps = json.dumps({**RIEN, **options}).encode()
    r = urllib.request.Request(BASE + '/api/v1/support-zips/now', data=corps, method='POST',
                               headers={**basic, 'Content-Type': 'application/json', 'Accept': 'application/zip'})
    try:
        resp = urllib.request.urlopen(r, timeout=180)
    except urllib.error.HTTPError as e:
        print('     support ZIP :', e.code, e.read()[:300], flush=True)
        return None, {}
    nom = re.search(r'filename="support-(.+)-\d{8}-\d{6}-\d+\.zip"', resp.headers.get('Content-Disposition', ''))
    z = zipfile.ZipFile(io.BytesIO(resp.read()))
    entrees = {}
    for n in z.namelist():
        i = n.find('/')
        if 0 <= i < len(n) - 1:
            entrees[n[i + 1:]] = z.read(n)
    return (nom.group(1) if nom else None), entrees


veille, avant_veille = jour(1), jour(2)
attendus = {f'hangar-{veille}.log.gz', f'request-{veille}.log.gz', f'audit/audit-{veille}.log.gz'}
leurres = {f'hangar-{avant_veille}.log.gz', f'outbound-request-{veille}.log.gz'}
contenus = {}
crees = []
try:
    for noeud in NOEUDS:
        dossier = f'{DONNEES}/log/{noeud}'
        if shell(f'test -d {dossier}').returncode != 0:
            continue
        for rel in sorted(attendus | leurres):
            chemin = f'{dossier}/{rel}'
            if shell(f'test -e {chemin}').returncode == 0:
                lu = shell(f'cat {chemin}').stdout
                contenus[(noeud, rel)] = lu
                print(f'     {noeud}/{rel} déjà présent : gardé tel quel', flush=True)
                continue
            octets = gzip.compress(f'{veille}T12:00:00.000Z INFO  {MARQUE} {noeud} {rel}\n'.encode())
            r = shell(f'mkdir -p "$(dirname {chemin})" && cat > {chemin}', octets)
            if verifie(r.returncode == 0, f'{noeud}/{rel} préparé ({r.stderr.decode(errors="replace").strip()})'):
                crees.append(chemin)
                contenus[(noeud, rel)] = octets
    verifie(any(n for n, _ in contenus), 'dossier des journaux trouvé pour au moins une instance')

    instance, entrees = archive({'archivedLogsDays': 1, 'limitFileSizes': False, 'limitZipSize': False})
    verifie(instance is not None, f'support ZIP de l\'instance qui répond ({instance})')
    noms = sorted(entrees)
    forme = re.compile(r'^log/archived-logs/(hangar|request|audit/audit)-(\d{4}-\d\d-\d\d)\.log\.gz$')
    hors = [n for n in noms if not forme.match(n) or forme.match(n).group(2) not in (jour(0), veille)]
    verifie(not hors, f'archivedLogsDays = 1 : seulement hangar, request, audit/audit d\'aujourd\'hui ou de la veille (hors : {hors})')
    # L'instance qui répond : celle dont les fichiers de la veille sont dans l'archive (les deux dossiers sont préparés).
    for rel in sorted(attendus):
        n = f'log/archived-logs/{rel}'
        if not verifie(n in entrees, f'{n} dans l\'archive'):
            continue
        try:
            texte = gzip.decompress(entrees[n])
            verifie(len(texte) > 0, f'{n} : gzip lisible ({len(texte)} octets)')
        except OSError as e:
            verifie(False, f'{n} : gzip lisible ({e})')
        verifie(any(entrees[n] == c for (nd, r), c in contenus.items() if r == rel),
                f'{n} : contenu identique au fichier du dossier de l\'instance')
    verifie(not any(f'log/archived-logs/{rel}' in entrees for rel in leurres),
            f'leurres absents (avant-veille, outbound-request) : {sorted(leurres)}')

    _, sans = archive({'archivedLogsDays': 0, 'logs': True})
    verifie(bool(sans), 'archivedLogsDays = 0 avec « logs » : archive rendue')
    verifie(not [n for n in sans if n.startswith('log/archived-logs/')], 'archivedLogsDays = 0 : aucune entrée log/archived-logs/')
finally:
    for chemin in crees:
        r = shell(f'rm -f {chemin}')
        if r.returncode != 0:
            print('     retrait impossible :', chemin, flush=True)

print(f'journaux-veille : {ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
