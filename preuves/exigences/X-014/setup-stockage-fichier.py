"""X-014 : passe « fichier » seule de exigences/X-014/setup-stockage.py (voir sa description) : S64 puis S61, stockage
« default » créé par la fin du setup (F-STOCKAGE-059, RG-STOCKAGE-124), sans rejouer les autres passes.
python3 setup-stockage-fichier.py <base> <mot de passe admin> <projet>."""
import pathlib, subprocess, sys

if len(sys.argv) != 4:
    sys.exit('usage : setup-stockage-fichier.py <base> <mot de passe admin> <projet>')
sys.exit(subprocess.run([sys.executable, '-I', str(pathlib.Path(__file__).resolve().parent / 'setup-stockage.py'),
                         *sys.argv[1:4], 'fichier']).returncode)
