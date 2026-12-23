"""X-014 : passe « api » seule de exigences/F-FORMATS-090/setup-formats.py (voir sa description) : preuve de F-FORMATS-089
(format coupé par le setup : ni dépôts, ni écrans, ni points d'accès). python3 formats-coupes.py <base> <mot de passe admin> <projet>."""
import pathlib, subprocess, sys

if len(sys.argv) != 4:
    sys.exit('usage : formats-coupes.py <base> <mot de passe admin> <projet>')
sys.exit(subprocess.run([sys.executable, '-I', str(pathlib.Path(__file__).resolve().parent / 'setup-formats.py'),
                         *sys.argv[1:4], 'api']).returncode)
