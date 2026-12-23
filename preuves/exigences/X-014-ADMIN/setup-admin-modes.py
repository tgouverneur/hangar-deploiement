"""X-014 : passe « modes » seule de exigences/X-014-ADMIN/setup-admin.py (voir sa description), pour les fonctions dont c'est
la preuve, sans rejouer les autres passes. python3 setup-admin-modes.py <base> <mot de passe admin> <projet>."""
import pathlib, subprocess, sys

if len(sys.argv) != 4:
    sys.exit('usage : setup-admin-modes.py <base> <mot de passe admin> <projet>')
sys.exit(subprocess.run([sys.executable, '-I', str(pathlib.Path(__file__).resolve().parent / 'setup-admin.py'),
                         *sys.argv[1:4], 'modes']).returncode)
