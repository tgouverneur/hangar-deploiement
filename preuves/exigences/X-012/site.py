"""X-012, X-013 : site hangar-site (F-INSTALLATION-028 à -035 ; spec INSTALLATION § 7 : R-I-32, R-I-33 ; RG-INSTALLATION-035
à -040).

outils/controler.sh site : copies du site identiques au chart, à l'installeur et au design system de cette version,
construction (pages, liens internes vérifiés), puis tests Playwright sur l'aperçu local, réseau limité à 127.0.0.1 :
chaque page hors ligne sans erreur, thèmes, animations et prefers-reduced-motion, guides numérotés avec leurs commandes,
fichier de valeurs du chart, /install-hangar.md (Markdown, toutes les sections) et /llms.txt. Arguments de
rejouer-preuves.sh : non utilisés.
"""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
from commun import lancer, racine

sys.exit(lancer("bash", "outils/controler.sh", "site", racine() / "hangar-site"))
