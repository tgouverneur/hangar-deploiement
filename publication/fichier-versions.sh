#!/usr/bin/env bash
# Étape « fichier des versions » de la publication (RG-INSTALLATION-031, -033) : ajoute l'entrée d'une version au fichier
# public des versions, ou contrôle un fichier. Format : publication/versions.schema.json (schemaVersion 1).
#
#   publication/fichier-versions.sh ajouter --fichier <versions.json> --version <X.Y.Z> --images <images.json>
#       --installeur-url <url> --installeur-sha256 <somme> --notes <url> [--chart <chart.json>] [--minimum-from <X.Y.Z>]
#       [--securite] [--date AAAA-MM-JJ]
#   publication/fichier-versions.sh verifier <versions.json>
#
# Une entrée n'est jamais retirée ni remplacée : une version déjà présente est refusée (code 1). « latest » est recalculé :
# la plus grande version stable, en ordre numérique. Écriture atomique ; le fichier n'est jamais laissé à moitié écrit.
# --minimum-from (défaut : la version elle-même si le fichier est vide, sinon la plus ancienne version du fichier).
. "$(dirname "$0")/commun.sh"

action="${1:-}"; shift || true
case "$action" in
  ajouter|verifier) ;;
  *) echec "usage : fichier-versions.sh ajouter … | verifier <versions.json>" ;;
esac

exec python3 -I - "$action" "$@" <<'PY'
import datetime, json, os, re, sys

V = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
D = re.compile(r"^sha256:[0-9a-f]{64}$")
REF = re.compile(r"^[A-Za-z0-9._:/-]+:[A-Za-z0-9._-]+$")
URL = re.compile(r"^https?://\S+$")
key = lambda v: tuple(int(x) for x in v.split("."))

def fail(msg):
    print(f"[fichier-versions] ERREUR : {msg}", file=sys.stderr)
    sys.exit(1)

def check(d, where):
    """Contrôle versions.schema.json, sans bibliothèque (le poste n'a que la bibliothèque standard)."""
    errs = []
    if not isinstance(d, dict): return ["racine : objet attendu"]
    extra = set(d) - {"schemaVersion", "latest", "releases"}
    if extra: errs.append(f"racine : champs en trop {sorted(extra)}")
    if d.get("schemaVersion") != 1: errs.append("schemaVersion : 1 attendu")
    rel = d.get("releases")
    if not isinstance(rel, list): return errs + ["releases : liste attendue"]
    seen = set()
    for i, r in enumerate(rel):
        p = f"releases[{i}]"
        if not isinstance(r, dict): errs.append(f"{p} : objet attendu"); continue
        allowed = {"version", "date", "channel", "minimumFrom", "security", "notes", "images", "chart", "installer"}
        need = allowed - {"chart"}
        if set(r) - allowed: errs.append(f"{p} : champs en trop {sorted(set(r) - allowed)}")
        if need - set(r): errs.append(f"{p} : champs manquants {sorted(need - set(r))}")
        v = r.get("version", "")
        if not (isinstance(v, str) and V.match(v)): errs.append(f"{p}.version : X.Y.Z attendu")
        elif v in seen: errs.append(f"{p}.version : {v} en double")
        else: seen.add(v)
        if not (isinstance(r.get("date"), str) and re.match(r"^\d{4}-\d{2}-\d{2}$", r["date"])): errs.append(f"{p}.date : AAAA-MM-JJ attendu")
        if r.get("channel") != "stable": errs.append(f"{p}.channel : stable attendu")
        if not (isinstance(r.get("minimumFrom"), str) and V.match(r["minimumFrom"])): errs.append(f"{p}.minimumFrom : X.Y.Z attendu")
        elif isinstance(v, str) and V.match(v) and key(r["minimumFrom"]) > key(v): errs.append(f"{p}.minimumFrom : au-dessus de la version")
        if not isinstance(r.get("security"), bool): errs.append(f"{p}.security : booléen attendu")
        if not (isinstance(r.get("notes"), str) and URL.match(r["notes"])): errs.append(f"{p}.notes : adresse web attendue")
        imgs = r.get("images")
        if not isinstance(imgs, dict) or set(imgs) != {"backend", "frontend", "postgres", "proxy"}:
            errs.append(f"{p}.images : backend, frontend, postgres, proxy attendus")
        else:
            for n, im in imgs.items():
                if not (isinstance(im, dict) and set(im) == {"reference", "digest"} and isinstance(im["reference"], str)
                        and REF.match(im["reference"]) and isinstance(im["digest"], str) and D.match(im["digest"])):
                    errs.append(f"{p}.images.{n} : reference et digest sha256 attendus")
        if "chart" in r:
            c = r["chart"]
            if not (isinstance(c, dict) and set(c) == {"reference", "version"} and str(c["reference"]).startswith("oci://")
                    and V.match(str(c["version"]))):
                errs.append(f"{p}.chart : reference oci:// et version attendues")
        ins = r.get("installer")
        if not (isinstance(ins, dict) and set(ins) == {"url", "sha256"} and URL.match(str(ins.get("url")))
                and re.match(r"^[0-9a-f]{64}$", str(ins.get("sha256")))):
            errs.append(f"{p}.installer : url et sha256 attendus")
    stable = [r["version"] for r in rel if isinstance(r, dict) and isinstance(r.get("version"), str) and V.match(r["version"])]
    if stable and d.get("latest") != max(stable, key=key): errs.append("latest : la plus grande version attendue")
    if not stable and "latest" in d: errs.append("latest : aucune version")
    return errs

args = sys.argv[1:]
action = args.pop(0)
if action == "verifier":
    if len(args) != 1: fail("usage : verifier <versions.json>")
    try:
        d = json.load(open(args[0], encoding="utf-8"))
    except Exception as e:
        fail(f"{args[0]} : JSON illisible ({e})")
    errs = check(d, args[0])
    if errs:
        for e in errs: print(f"  - {e}", file=sys.stderr)
        fail(f"{args[0]} : {len(errs)} défaut(s)")
    print(f"[fichier-versions] OK : {args[0]} ({len(d['releases'])} version(s), latest {d.get('latest')})", file=sys.stderr)
    sys.exit(0)

o = {"--securite": False, "--chart": None, "--minimum-from": None, "--date": None}
while args:
    a = args.pop(0)
    if a == "--securite": o[a] = True; continue
    if a not in ("--fichier", "--version", "--images", "--installeur-url", "--installeur-sha256", "--notes", "--chart",
                 "--minimum-from", "--date") or not args:
        fail(f"option inconnue ou sans valeur : {a}")
    o[a] = args.pop(0)
for k in ("--fichier", "--version", "--images", "--installeur-url", "--installeur-sha256", "--notes"):
    if not o.get(k): fail(f"{k} est obligatoire")
v = o["--version"]
if not V.match(v): fail("--version : X.Y.Z attendu (pas de préversion)")
path = o["--fichier"]
if os.path.exists(path):
    try:
        d = json.load(open(path, encoding="utf-8"))
    except Exception as e:
        fail(f"{path} : JSON illisible ({e})")
    errs = check(d, path)
    if errs: fail(f"{path} : fichier existant invalide ({'; '.join(errs)})")
else:
    d = {"schemaVersion": 1, "releases": []}
if any(r["version"] == v for r in d["releases"]):
    fail(f"la version {v} est déjà dans {path} : une entrée n'est jamais remplacée")
images = json.load(open(o["--images"], encoding="utf-8"))
entry = {
    "version": v,
    "date": o["--date"] or datetime.date.today().isoformat(),
    "channel": "stable",
    "minimumFrom": o["--minimum-from"] or (min((r["version"] for r in d["releases"]), key=key) if d["releases"] else v),
    "security": o["--securite"],
    "notes": o["--notes"],
    "images": {n: images[n] for n in ("backend", "frontend", "postgres", "proxy")},
    "installer": {"url": o["--installeur-url"], "sha256": o["--installeur-sha256"]},
}
if o["--chart"]:
    entry["chart"] = json.load(open(o["--chart"], encoding="utf-8"))
d["releases"].append(entry)
d["releases"].sort(key=lambda r: key(r["version"]))
d["latest"] = max((r["version"] for r in d["releases"]), key=key)
d = {"schemaVersion": 1, "latest": d["latest"], "releases": d["releases"]}
errs = check(d, path)
if errs: fail("entrée refusée : " + "; ".join(errs))
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(d, f, indent=2); f.write("\n")
os.replace(tmp, path)
print(f"[fichier-versions] OK : {v} ajoutée à {path} (latest {d['latest']})", file=sys.stderr)
PY
