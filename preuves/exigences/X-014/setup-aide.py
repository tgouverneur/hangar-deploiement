"""X-014, X-015 : l'aide de l'assistant de setup sur une installation neuve (F-AIDE-007, RG-AIDE-015 ; cas R-A-16 de
modules/aide/spec.md). Joué comme les scénarios de Q-TRAITEMENTS-007 (fichier <preuves>/<F-…>/scenario).

Le setup ne se passe qu'une fois par base : ce scénario monte, à côté de la pile et sans la toucher, l'installation neuve
d'essai de exigences/X-014/setup-securite.py (même classe Installation : serveur de l'image de la pile sur une base et un
volume vides, écrans de l'image de la pile publiés sur 127.0.0.1), puis :
1. avant le setup, par l'API : setup requis, tout le reste refusé (503 setup.required), aucune connexion ;
2. à l'écran (exigences/X-014/aide-setup.ecran.ts, conteneur Playwright de [rejouer-preuves]) : /help ne sert que
   l'assistant ; l'aide du jeton et de chaque étape s'ouvre dans le panneau sur la section de install/setup-wizard qui
   porte l'identifiant de l'étape, sans « Open full page » ; chaque étape offerte a sa section ; le setup va jusqu'au bout ;
   l'administrateur créé se connecte ; la documentation s'ouvre ; aucune requête hors de l'installation ;
3. après, par l'API : plus aucun compte par défaut (« admin » refusé), seuls l'administrateur créé et anonymous, jeton
   refusé (409 setup.finished).

python3 setup-aide.py <base> <mot de passe admin> <projet>, depuis l'hôte, dans le dépôt hangar-deploiement de la pile.
Tout est retiré à la fin, quoi qu'il arrive. Code 0 si tout passe.
"""
import importlib.util, json, os, pathlib, secrets, subprocess, sys, tempfile

ICI = pathlib.Path(__file__).resolve().parent
sys.dont_write_bytecode = True  # aucun __pycache__ laissé dans les preuves
_spec = importlib.util.spec_from_file_location('setup_securite', ICI / 'setup-securite.py')
ss = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ss)
ADMIN = 'x015.aide'


def avant(inst):
    c = ss.Client(inst.base)
    code, rep = c.appel('GET', '/setup')
    ss.verif('installation neuve : setup requis', (code, rep.get('required')), (200, True))
    code, rep = c.appel('GET', '/repositories')
    ss.verif('avant le setup, le reste est refusé (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))
    code, rep = c.appel('POST', '/session', {'username': 'admin', 'password': inst.mdp_admin})
    ss.verif('avant le setup, aucune connexion (503 setup.required)', (code, rep.get('code')), (503, 'setup.required'))


def ecran(inst, mdp):
    fichier = os.path.join(inst.dossier, 'aide.env')
    with open(os.open(fichier, os.O_CREAT | os.O_WRONLY | os.O_TRUNC, 0o600), 'w', encoding='utf-8') as f:
        f.write(f'BASE_URL={inst.base}\nHANGAR_X014_JETON={inst.jeton}\nHANGAR_X014_MDP={mdp}\n')
    rapport = tempfile.mkdtemp(prefix='x015-rapport-')
    os.chmod(rapport, 0o777)
    script = ('set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; '
              'PLAYWRIGHT_JSON_OUTPUT_NAME=/r/aide.json npx playwright test --config exigences/X-014/playwright.config.ts '
              '--workers=1 --reporter=line,json exigences/X-014/aide-setup.ecran.ts')
    r = subprocess.run(['docker', 'run', '--rm', '--network', 'host', '-u', f'{os.getuid()}:{os.getgid()}', '-e', 'HOME=/tmp',
                        '--env-file', fichier, '-v', f'{ss.PREUVES}:/p', '-v', f'{rapport}:/r', '-w', '/p', ss.IMG_PLAYWRIGHT,
                        'sh', '-c', script])
    os.unlink(fichier)
    try:
        donnees = json.load(open(os.path.join(rapport, 'aide.json'), encoding='utf-8'))
        stats = donnees.get('stats') or {}
        resultat = (stats.get('expected', 0) > 0, stats.get('unexpected', 1), stats.get('flaky', 0))
    except (OSError, ValueError):
        resultat = ('rapport absent', r.returncode)
    ss.verif('assistant à l\'écran (aide-setup.ecran.ts) : aide du jeton et de chaque étape, fin, documentation', resultat, (True, 0, 0))
    subprocess.run(['rm', '-rf', rapport])


def apres(inst, mdp):
    for nom in ('admin', 'administrator'):
        code, _ = ss.Client(inst.base).appel('POST', '/session', {'username': nom, 'password': inst.mdp_admin})
        ss.verif(f'après le setup : « {nom} » ne se connecte pas', code, 401)
    ss.verif('après le setup : seuls l\'administrateur créé et anonymous', inst.utilisateurs_en_base(), ['anonymous', ADMIN])
    code, rep = ss.Client(inst.base).appel('POST', '/setup/session', {'token': inst.jeton})
    ss.verif('après le setup : jeton refusé (409 setup.finished)', (code, rep.get('code')), (409, 'setup.finished'))
    a = ss.Client(inst.base)
    code, _ = a.appel('POST', '/session', {'username': ADMIN, 'password': mdp})
    ss.verif('l\'administrateur créé se connecte', code, 200)


def hote(_base, mdp_pile, projet):
    inst = ss.Installation(projet, mdp_pile or ss.valeur_env('HANGAR_ADMIN_PASSWORD', 'x015-ancien-mot-de-passe'))
    mdp = 'x015-' + secrets.token_hex(6) + '7'
    try:
        print(f'--- installation neuve sur {inst.base}', flush=True)
        inst.demarrer()
        avant(inst)
        ecran(inst, mdp)
        apres(inst, mdp)
    except Exception as e:  # noqa: BLE001 : le nettoyage doit avoir lieu
        ss.verif(f'scénario interrompu : {e}', False, True)
    finally:
        inst.retirer()
        subprocess.run(['rm', '-rf', inst.dossier])
        print('installation d\'essai (serveur, écrans, volume, base) retirée', flush=True)
    print(f'setup-aide : {ss.ok} OK, {ss.ko} en échec')
    return 1 if ss.ko else 0


if __name__ == '__main__':
    if len(sys.argv) < 4:
        sys.exit('usage : setup-aide.py <base> <mot de passe admin> <projet>')
    sys.exit(hote(*sys.argv[1:4]))
