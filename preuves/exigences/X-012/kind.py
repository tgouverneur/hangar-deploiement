"""X-012, Kubernetes (F-INSTALLATION-001 à -011 ; spec INSTALLATION § 7 : R-I-22, R-I-24, R-I-25, R-I-26 sans migration,
R-I-28 (ports docker : docker login, push et pull par le port de nœud, en HTTPS ; coupés par défaut), R-I-29, R-I-35 ; X-014 sur Kubernetes : jeton au journal, assistant mené jusqu'au bout, aucun compte par défaut).

Publie une version d'essai par le pipeline local (images construites depuis les dépôts, chart empaqueté et figé par
empreinte, D-044 : contrôlé par publication.py), puis joue outils/essai-chart-kind.sh avec ces images, sous le [verrou]
pile-2 (le cluster kind compte comme une pile, D-024) : installation par étiquette et empreinte (celle sous laquelle les
nœuds connaissent les images chargées, relais nginx compris), puis mises à jour par étiquette seule (chart du dépôt).
Arguments de rejouer-preuves.sh (base, mot de passe, projet) : non utilisés.
"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
from commun import lancer, nouvelle_serie, publier, images

n, _, _ = nouvelle_serie()
if publier(n) != 0: sys.exit("publication locale en échec")
# Le fichier des versions nomme le registre vu d'une VM (10.0.2.2:5000) ; le poste le joint par 127.0.0.1:5000, où les images
# sont poussées (outils/publication-locale.sh) : même registre, mêmes images.
backend, frontend = (i.replace("10.0.2.2:5000/", "127.0.0.1:5000/", 1) for i in images(n))
for i in (backend, frontend):
    if lancer("docker", "pull", "-q", i) != 0: sys.exit(f"image {i} introuvable dans le registre de l'essai")
essai = ["bash", "outils/essai-chart-kind.sh", "--backend", backend, "--frontend", frontend]
# Le cluster compte comme une pile (D-024). HANGAR_VERROU_KIND=rejeu : le rejeu a pris son verrou de pile pour ce seul
# cluster (rejeu limité aux fonctions de ce scénario) ; sinon le cluster prend l'autre verrou de pile.
if os.environ.get("HANGAR_VERROU_KIND") == "rejeu":
    sys.exit(lancer(*essai))
autre = "pile-1" if os.environ.get("HANGAR_VERROU_REJEU") == "pile-2" else "pile-2"
sys.exit(lancer("bash", "outils/verrou.sh", "executer", autre, "--attente", "3600", "--qui", f"verification-installation-kind-{os.getpid()}",
                "--", *essai))
