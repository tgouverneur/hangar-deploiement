"""X-012, Kubernetes (F-INSTALLATION-001 à -011 ; spec INSTALLATION § 7 : R-I-22, R-I-24, R-I-25, R-I-26 sans migration,
R-I-29 ; X-014 sur Kubernetes : jeton au journal, assistant mené jusqu'au bout, aucun compte par défaut).

Publie une version d'essai par le pipeline local (images construites depuis les dépôts, chart empaqueté), puis joue
outils/essai-chart-kind.sh avec ces images, sous le [verrou] pile-2 (le cluster kind compte comme une pile, D-024).
Arguments de rejouer-preuves.sh (base, mot de passe, projet) : non utilisés.
"""
import sys
sys.path.insert(0, __import__("os").path.dirname(__file__))
from commun import lancer, nouvelle_serie, publier, images

n, _, _ = nouvelle_serie()
if publier(n) != 0: sys.exit("publication locale en échec")
backend, frontend = images(n)
for i in (backend, frontend):
    if lancer("docker", "pull", "-q", i) != 0: sys.exit(f"image {i} introuvable dans le registre de l'essai")
autre = "pile-1" if __import__("os").environ.get("HANGAR_VERROU_REJEU") == "pile-2" else "pile-2"
sys.exit(lancer("bash", "outils/verrou.sh", "executer", autre, "--attente", "3600", "--qui", "verification-installation-kind",
                "--", "bash", "outils/essai-chart-kind.sh", "--backend", backend, "--frontend", frontend))
