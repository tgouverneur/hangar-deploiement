"""X-004, rattrapage F (STOCKAGE, F-STOCKAGE-048, F-STOCKAGE-049 ; RG-STOCKAGE-107, RG-STOCKAGE-108, E-STOCKAGE-007).
python3 schema-rf.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Lecture seule de la base.

La pile a été installée sur une base vide (ou mise à jour) : le schéma vient des seules migrations versionnées de Hangar,
appliquées dans l'ordre et toutes réussies (historique Flyway), une seule fois chacune malgré deux instances démarrées
ensemble ; les tables de chaque module existent.
Le redémarrage d'une instance sans rien migrer et le refus d'une base plus récente : demarrage-rf.py (F-STOCKAGE-050).
"""
import os, subprocess, sys

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]
ok = ko = 0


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


n, echecs, doubles = (int(x) for x in sql(
    'select count(*), count(*) filter (where not success), count(*) - count(distinct version) '
    'from flyway_schema_history where version is not null').split('|'))
verifie(n > 0 and echecs == 0, f'F-STOCKAGE-049 : {n} migrations versionnées appliquées, {echecs} en échec')
verifie(doubles == 0, f'F-STOCKAGE-049 : chaque migration appliquée une seule fois malgré deux instances ({doubles} doublon)')
ordre = sql("select bool_and(ok) from (select installed_rank, string_to_array(version, '.')::int[] >= "
            "lag(string_to_array(version, '.')::int[]) over (order by installed_rank) as ok "
            "from flyway_schema_history where version is not null) x where ok is not null")
verifie(ordre in ('t', ''), f'F-STOCKAGE-049 : migrations appliquées dans l\'ordre des versions ({ordre})')
absentes = sql("select string_agg(t, ',') from unnest(array['stockage', 'tache', 'contenu_fichier', 'admin_instance', "
               "'configuration', 'shedlock', 'spring_session']) t where to_regclass(t) is null")
verifie(absentes == '', f'F-STOCKAGE-048 : tables des modules présentes (absentes : « {absentes} »)')
print(f'schema-rf : {ok} OK, {ko} KO', flush=True)
sys.exit(1 if ko else 0)
