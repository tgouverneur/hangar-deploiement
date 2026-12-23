"""X-014 : passes « sans-maven » et « ecran » de exigences/F-FORMATS-090/setup-formats.py (voir sa description) : preuve de
F-FORMATS-090 (étape « Formats » du setup, par l'API et à l'écran). python3 etape-formats.py <base> <mot de passe admin> <projet>."""
import pathlib, subprocess, sys

if len(sys.argv) != 4:
    sys.exit('usage : etape-formats.py <base> <mot de passe admin> <projet>')
sys.exit(subprocess.run([sys.executable, '-I', str(pathlib.Path(__file__).resolve().parent / 'setup-formats.py'),
                         *sys.argv[1:4], 'sans-maven', 'ecran']).returncode)
