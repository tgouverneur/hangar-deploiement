"""Outils communs des scénarios d'INSTALLATION (X-012, X-016 ; D-024, D-028, Q-TRAITEMENTS-007).

Ces scénarios ne jouent pas contre la pile Docker Compose : ils lancent les essais d'installation (machine Debian vierge,
cluster kind, site, pipeline local), qui posent et retirent leur propre environnement. Joués par
outils/rejouer-preuves.sh, en dernier, un à la fois, sous le [verrou] de la pile du rejeu (pile-1 ou pile-2) ; le cluster
kind prend en plus l'autre verrou de pile (outils/verrou.sh executer pile-2|pile-1).
"""
import json, os, re, subprocess, sys
from pathlib import Path

DEPLOIEMENT = Path(__file__).resolve().parents[3]


def racine():
    r = os.environ.get("HANGAR_RACINE")
    if r: return Path(r)
    for p in DEPLOIEMENT.parents:
        if (p / "hangar-analysis").is_dir(): return p
    return DEPLOIEMENT.parent


SORTIE = racine() / ".publication"


def lancer(*cmd, env=None):
    print("[scénario] " + " ".join(str(c) for c in cmd), file=sys.stderr, flush=True)
    return subprocess.run([str(c) for c in cmd], cwd=DEPLOIEMENT, env={**os.environ, **(env or {})}).returncode


def versions_publiees():
    try: return [r["version"] for r in json.load(open(SORTIE / "versions.json"))["releases"]]
    except (OSError, ValueError, KeyError): return []


def nouvelle_serie():
    """Première série 0.<m>.0 libre (m ≥ 20) du fichier des versions de l'essai : N, N+1, N+2."""
    m = 20
    for v in versions_publiees():
        x = re.match(r"^0\.(\d+)\.\d+$", v)
        if x and int(x.group(1)) >= m: m = int(x.group(1)) + 1
    return f"0.{m}.0", f"0.{m}.1", f"0.{m}.2"


def publier(version, adresse_site="https://10.0.2.2:5443"):
    """Essai local du pipeline (outils/publication-locale.sh) : images, chart, installeur, fichier des versions, site."""
    return lancer("bash", "outils/publication-locale.sh", version, "--adresse-site", adresse_site)


def images(version):
    d = json.load(open(SORTIE / version / "images.json"))
    return d["backend"]["reference"], d["frontend"]["reference"]
