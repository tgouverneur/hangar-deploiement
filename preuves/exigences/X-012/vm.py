"""X-012, X-014, X-017 sur VM (F-INSTALLATION-012 à -022, -024 ; spec INSTALLATION § 7 : R-I-01, R-I-05, R-I-06, R-I-07,
R-I-08, R-I-09, R-I-10, R-I-11, R-I-12, R-I-13, R-I-19 côté hôte).

Contrôles sans machine (tests/installeur-vm.sh : refus, options, demandes falsifiées), puis trois versions d'essai par le
pipeline local (N, N+1 avec une migration, N+2 jamais saine : tests/vm/versions-essai.sh), site et registre de l'essai
servis, puis tests/vm/essai-vm.sh sur une machine Debian 13 vierge, supprimée en sortant. Joué sous le [verrou] de la pile
du rejeu. Arguments de rejouer-preuves.sh : non utilisés.
"""
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, __import__("os").path.dirname(__file__))
from commun import lancer, nouvelle_serie, publier

if lancer("bash", "tests/installeur-vm.sh") != 0: sys.exit("tests/installeur-vm.sh en échec")
n, n1, n2 = nouvelle_serie()
if publier(n) != 0: sys.exit("publication locale en échec")
if lancer("bash", "tests/vm/versions-essai.sh", n, n1, n2, "--adresse-site", "https://10.0.2.2:5443") != 0:
    sys.exit("versions d'essai en échec")
try:
    if lancer("bash", "outils/publication-locale.sh", "servir") != 0: sys.exit("site de l'essai pas servi")
    code = lancer("bash", "tests/vm/essai-vm.sh", n, n1, n2)
finally:
    lancer("bash", "outils/publication-locale.sh", "arreter")
sys.exit(code)
