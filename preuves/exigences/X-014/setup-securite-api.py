"""X-014 : passe « api » seule de exigences/X-014/setup-securite.py (voir sa description), pour les fonctions dont c'est la
preuve, sans rejouer l'autre passe. python3 setup-securite-api.py <base> <mot de passe admin> <projet>."""
import pathlib, subprocess, sys

if len(sys.argv) != 4:
    sys.exit('usage : setup-securite-api.py <base> <mot de passe admin> <projet>')
sys.exit(subprocess.run([sys.executable, '-I', str(pathlib.Path(__file__).resolve().parent / 'setup-securite.py'),
                         *sys.argv[1:4], 'api']).returncode)
