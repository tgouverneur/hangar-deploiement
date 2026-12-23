"""X-002, X-004, D-028, rattrapage F (STOCKAGE, F-STOCKAGE-048, F-STOCKAGE-049, F-STOCKAGE-050 ; RG-STOCKAGE-107,
RG-STOCKAGE-108, E-STOCKAGE-007). python3 demarrage-rf.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>.

Observable seulement au démarrage d'une instance, d'où ce scénario (D-028) :
- F-STOCKAGE-048 et -049 : la pile a été installée sur une base vide ; le schéma vient des seules migrations versionnées
  (historique Flyway sans échec, tables de chaque module présentes) ; une instance redémarrée sur ce schéma démarre sans
  rien migrer (historique inchangé).
- F-STOCKAGE-050 : une migration inconnue de la version lancée est ajoutée à l'historique ; backend-2, redémarré, refuse de
  démarrer avec « The database was written by a newer Hangar version. » et ne répond pas ; backend-1, déjà démarré, sert
  toujours. La ligne est retirée : backend-2 redémarre et rejoint la grappe.
"""
import json, os, subprocess, sys, time, urllib.request, urllib.error, base64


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
B2 = f'{PROJET}-backend-2-1'
MESSAGE = 'The database was written by a newer Hangar version.'


def env(cle, defaut):
    chemin = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '.env')
    try:
        for ligne in open(chemin, encoding='utf-8'):
            if ligne.startswith(cle + '='):
                return ligne.split('=', 1)[1].strip() or defaut
    except OSError:
        pass
    return defaut


BASE_SQL = ['docker', 'exec', f'{PROJET}-postgres-1', 'psql', '-U', env('HANGAR_DB_USER', 'hangar'), '-d',
            env('HANGAR_DB_NAME', 'hangar'), '-tAF', '|', '-c']


def sql(q):
    return subprocess.run(BASE_SQL + [q], capture_output=True, text=True, check=True).stdout.strip()


def verifie(cond, texte):
    global ok, ko
    if cond:
        ok += 1; print('OK  ', texte, flush=True)
    else:
        ko += 1; print('KO  ', texte, flush=True)
    return cond


def sante(instance):
    return subprocess.run(['docker', 'exec', f'{PROJET}-repartiteur-1', 'curl', '-sf', '-m', '5',
                           f'http://{instance}:8080{env("HANGAR_BACKEND_SANTE", "/actuator/health")}'],
                          capture_output=True).returncode == 0


def req(m, path):
    r = urllib.request.Request(BASE + path, method=m, headers=basic)
    try:
        return urllib.request.urlopen(r, timeout=30).status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception:
        return 0


# F-STOCKAGE-048, -049 : schéma par les migrations versionnées.
historique = sql('select count(*), count(*) filter (where not success), max(installed_rank) from flyway_schema_history')
n, echecs, rang = (int(x) for x in historique.split('|'))
verifie(n > 0 and echecs == 0, f'historique des migrations : {n} lignes, {echecs} en échec')
tables = sql("select string_agg(t, ',') from unnest(array['stockage', 'tache', 'contenu_fichier', 'admin_instance', "
             "'configuration', 'shedlock']) t where to_regclass(t) is null")
verifie(tables == '', f'tables des modules présentes (absentes : « {tables} »)')

sql(f"insert into flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, "
    f"execution_time, success) values ({rang + 1}, '99999', 'x002 future', 'SQL', 'V99999__x002_future.sql', 0, 'x002', 0, true)")
try:
    depuis = time.strftime('%Y-%m-%dT%H:%M:%S', time.gmtime())
    subprocess.run(['docker', 'restart', B2], check=True, capture_output=True)
    vu = False
    for _ in range(90):
        journal = subprocess.run(['docker', 'logs', '--since', depuis, B2], capture_output=True, text=True,
                                 errors='replace')
        if MESSAGE in journal.stdout + journal.stderr:
            vu = True; break
        time.sleep(1)
    verifie(vu, f'F-STOCKAGE-050 : backend-2 redémarré sur une base plus récente refuse de démarrer (« {MESSAGE} »)')
    repond = False
    for _ in range(5):
        repond = repond or sante('backend-2')
        time.sleep(2)
    verifie(not repond, 'F-STOCKAGE-050 : backend-2 ne sert pas sur cette base')
    verifie(sante('backend-1') and req('GET', '/api/v1/storages') == 200, 'backend-1, déjà démarré, sert toujours')
    verifie(sql("select count(*) from flyway_schema_history") == str(n + 1), 'rien n\'a été migré par backend-2')
finally:
    sql("delete from flyway_schema_history where version = '99999' and installed_by = 'x002'")
subprocess.run(['docker', 'restart', B2], capture_output=True)
revenu = False
for _ in range(180):
    if sante('backend-2'):
        revenu = True; break
    time.sleep(1)
verifie(revenu, 'F-STOCKAGE-049 : la ligne retirée, backend-2 redémarre sur le schéma à jour')
verifie(sql('select count(*), max(installed_rank) from flyway_schema_history') == f'{n}|{rang}',
        'F-STOCKAGE-049 : rien à migrer au redémarrage, historique inchangé')
print(f'demarrage-rf : {ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
