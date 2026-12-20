#!/usr/bin/env python3
"""D-019 : aucun texte de nexus-public recopié dans ce que l'écran affiche.

    textes-origine.py <nexus-public> <fichier>... [--permis <fichier>]

Fichiers comparés : traduction JSON (valeurs) ; Java (chaînes, y compris celles faites de morceaux concaténés,
« "Task " + id + " is not running." ») ; YAML d'un contrat (valeurs des clés message, detail, title, label, helpText,
summary, et textes entre `…` des descriptions). Les messages du serveur s'affichent tels quels à l'écran : ils sont
comparés comme les traductions (vérification de la vague 2).

Compare chaque texte des fichiers de traduction (valeurs JSON) aux textes de l'interface et des messages de nexus-public
(chaînes des .js, .jsx, .ts, .tsx, .java ; valeurs des .properties), sous public/, sans baseapp-debug.js, thirdparty/ ni
buildsupport/ (BRIEF § 5). Comparaison normalisée (casse, ponctuation et paramètres retirés), à partir de 4 mots : un
libellé d'un ou deux mots (« Save », « User ID ») est un vocabulaire commun, pas une copie. --permis : une phrase
normalisée par ligne, acceptée (décision écrite). Code 0 : aucun texte identique ; 1 : la liste (fichier, clé, texte) ;
2 : nexus-public introuvable (jamais de « propre » sans comparaison).
"""
import json, os, re, sys

LIT = re.compile(r'"((?:[^"\\\n]|\\.){12,400})"|\'((?:[^\'\\\n]|\\.){12,400})\'|`([^`]{12,400})`')
PARAM = re.compile(r'\{\{?[^}]*\}?\}|\$\{[^}]*\}|%[sd]|\{\d+\}|<[^>]+>')
EXCLUS = ('baseapp-debug.js',)
DOSSIERS_EXCLUS = {'.git', 'node_modules', 'target', 'dist', 'thirdparty', 'buildsupport'}


def norm(s):
    s = PARAM.sub(' ', s).replace('\\n', ' ').replace("\\'", "'")
    s = re.sub(r"[^a-z0-9' ]+", ' ', s.lower())
    return re.sub(r'\s+', ' ', s).strip()


def assez_long(n):
    return len(n.split()) >= 4 and re.search(r'[a-z]{3}', n)


def textes_origine(nexus):
    vus = {}
    for d, dirs, fs in os.walk(os.path.join(nexus, 'public')):
        dirs[:] = [x for x in dirs if x not in DOSSIERS_EXCLUS]
        for f in fs:
            if f in EXCLUS or not f.endswith(('.js', '.jsx', '.ts', '.tsx', '.java', '.properties')):
                continue
            p = os.path.join(d, f)
            try:
                t = open(p, encoding='utf-8', errors='ignore').read()
            except OSError:
                continue
            if f.endswith('.properties'):
                vals = [l.split('=', 1)[1] for l in t.splitlines() if '=' in l and not l.lstrip().startswith('#')]
            else:
                vals = [next(g for g in m.groups() if g is not None) for m in LIT.finditer(t)]
            for v in vals:
                n = norm(v)
                if assez_long(n):
                    vus.setdefault(n, os.path.relpath(p, nexus))
    return vus


def feuilles(o, cle=''):
    if isinstance(o, dict):
        for k, v in o.items():
            yield from feuilles(v, f'{cle}.{k}' if cle else k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            yield from feuilles(v, f'{cle}[{i}]')
    elif isinstance(o, str):
        yield cle, o


JAVA_SEQ = re.compile(r'"((?:[^"\\\n]|\\.)*)"((?:\s*\+\s*[^;"+]+?\s*\+\s*"(?:[^"\\\n]|\\.)*")*)')
JAVA_PART = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def textes_java(f):
    t = open(f, encoding='utf-8', errors='ignore').read()
    for m in JAVA_SEQ.finditer(t):
        morceaux = [m.group(1)] + JAVA_PART.findall(m.group(2) or '')
        yield f'ligne {t.count(chr(10), 0, m.start()) + 1}', ' {} '.join(morceaux)


YAML_CLE = re.compile(r'^\s*-?\s*(message|detail|title|label|helpText|summary):\s*[\'"]?(.+?)[\'"]?\s*$')


def textes_yaml(f):
    """Lecture ligne à ligne (sans bibliothèque YAML : l'image python de [controler] n'en a pas)."""
    for n, ligne in enumerate(open(f, encoding='utf-8'), 1):
        m = YAML_CLE.match(ligne)
        if m:
            yield f'ligne {n}', m.group(2)
        for s in re.findall(r'`([^`]{12,400})`', ligne):
            yield f'ligne {n}', s


def textes_de(f):
    if f.endswith('.java'):
        return textes_java(f)
    if f.endswith(('.yaml', '.yml')):
        return textes_yaml(f)
    return feuilles(json.load(open(f, encoding='utf-8')))


def main(args):
    permis_f = None
    if '--permis' in args:
        i = args.index('--permis'); permis_f = args[i + 1]; del args[i:i + 2]
    if len(args) < 2:
        print(__doc__, file=sys.stderr); return 2
    nexus, fichiers = args[0], args[1:]
    if not os.path.isdir(os.path.join(nexus, 'public')):
        print(f'nexus-public introuvable ({nexus}) : textes non comparables', file=sys.stderr); return 2
    permis = set()
    if permis_f and os.path.exists(permis_f):
        permis = {norm(l) for l in open(permis_f, encoding='utf-8') if l.strip() and not l.startswith('#')}
    origine = textes_origine(nexus)
    trouves = 0
    for f in fichiers:
        for cle, v in textes_de(f):
            n = norm(v)
            if assez_long(n) and n in origine and n not in permis:
                trouves += 1
                print(f'{f}: {cle}: « {v} » identique à nexus-public ({origine[n]})')
    print(f'{len(origine)} textes de nexus-public comparés ; {trouves} texte(s) identique(s)', file=sys.stderr)
    return 1 if trouves else 0


sys.exit(main(sys.argv[1:]))
