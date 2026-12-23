"""Rattrapage F, FORMATS (F-FORMATS-011, RG-FORMATS-032) : le corps d'un envoi maven ou ivy refusé est lu jusqu'au bout,
et la connexion reste ouverte pour la requête suivante.
python3 formats-vidange.py <base> <mot de passe admin> <préfixe des conteneurs (projet)>. Code 0 si tout passe.

Le répartiteur lit tout le corps d'une requête avant de la passer au serveur : rien ne se voit depuis un client de la pile.
Le scénario parle donc directement à une instance, depuis le conteneur du répartiteur (réseau interne), avec `curl`
(choix de la vérification FORMATS, rattrapage F ; joué comme les scénarios D-028, sans tuer d'instance). Deux PUT de 8 Mo,
sans « Expect: 100-continue », avec de mauvais identifiants, envoyés l'un après l'autre sur la même connexion :
- agent « Apache-Maven/3.9.9 » : 401 puis 401, la seconde requête réutilise la connexion (le corps a été lu) ;
- agent « Apache Ivy/2.5.2 », dépôt inconnu avec de bons identifiants : 404 puis 404, connexion réutilisée ;
- agent « curl/8 » (hors du réglage hangar.repository.exhaust-agents) : 401, le corps n'est pas lu : le serveur ferme la
  connexion, la seconde requête en ouvre une autre.
Les deux instances sont essayées.
"""
import re, subprocess, sys

BASE, P, PROJET = sys.argv[1], sys.argv[2], sys.argv[3]


def compte_admin(mdp):
    """Administrateur de la pile (X-014, RG-SECURITE-151 : plus de compte « admin » sur une pile neuve) : celui que le
    setup de la démonstration crée (.env : HANGAR_DEMO_UTILISATEUR, HANGAR_DEMO_MOT_DE_PASSE) ; à défaut, « admin »."""
    import os, pathlib
    def lire(cle):
        if os.environ.get(cle):
            return os.environ[cle]
        for f in ('.env', '.env.example'):
            p = pathlib.Path(__file__).resolve().parents[3] / f
            if p.is_file():
                for ligne in p.read_text(encoding='utf-8').splitlines():
                    if ligne.startswith(cle + '='):
                        return ligne.split('=', 1)[1].strip()
        return None
    nom, secret = lire('HANGAR_DEMO_UTILISATEUR'), lire('HANGAR_DEMO_MOT_DE_PASSE')
    return (nom, secret) if nom and secret else ('admin', mdp)


COMPTE, P = compte_admin(P)
REP = f'{PROJET}-repartiteur-1'
ok = ko = 0


def verif(lib, obtenu, attendu):
    global ok, ko
    if obtenu == attendu:
        ok += 1; print(f'OK    {lib} ({obtenu})', flush=True)
    else:
        ko += 1; print(f'ECHEC {lib} : obtenu {obtenu!r}, attendu {attendu!r}', flush=True)


def deux_envois(instance, agent, ident, chemin):
    """Deux PUT de 8 Mo sur la même invocation de curl (même connexion si le serveur la garde) : codes et réutilisation."""
    url = f'http://{instance}:8080/repository/{chemin}'
    script = ('head -c 8388608 /dev/zero > /tmp/f011 && '
              f'curl -sv -o /dev/null -w "CODE=%{{http_code}}\\n" -H "Expect:" -A "{agent}" -u "{ident}" '
              f'-T /tmp/f011 "{url}" -T /tmp/f011 "{url}" 2>&1; rm -f /tmp/f011')
    r = subprocess.run(['docker', 'exec', REP, 'sh', '-c', script], capture_output=True, text=True, timeout=120)
    sortie = r.stdout + r.stderr
    codes = re.findall(r'CODE=(\d{3})', sortie)
    reutilisee = bool(re.search(r'Re-?using existing( \w+)? connection', sortie))
    return codes, reutilisee


for inst in ('backend-1', 'backend-2'):
    codes, reut = deux_envois(inst, 'Apache-Maven/3.9.9 (Java 21; Linux)', 'personne:mauvais',
                              'maven-releases-ex/com/example/big/1.0/big-1.0.jar')
    verif(f'{inst} : maven, identifiants refusés : deux 401', codes, ['401', '401'])
    verif(f'{inst} : maven : connexion réutilisée (corps lu)', reut, True)
    codes, reut = deux_envois(inst, 'Apache Ivy/2.5.2', f'{COMPTE}:{P}', 'depot-inconnu-f011/x/y/1.0/y-1.0.jar')
    verif(f'{inst} : ivy, dépôt inconnu : deux 404', codes, ['404', '404'])
    verif(f'{inst} : ivy : connexion réutilisée (corps lu)', reut, True)
    codes, reut = deux_envois(inst, 'curl/8', 'personne:mauvais', 'maven-releases-ex/com/example/big/1.0/big-1.0.jar')
    verif(f'{inst} : curl, identifiants refusés : premier 401', codes[:1], ['401'])
    verif(f'{inst} : curl : connexion non réutilisée (corps non lu)', reut, False)

print(f'{ok} OK, {ko} en échec')
sys.exit(1 if ko else 0)
