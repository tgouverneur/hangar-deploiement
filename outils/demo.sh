#!/usr/bin/env bash
# [demo] La démonstration : des données fictives complètes, créées PAR L'APPLICATION ELLE-MÊME (son API), recréées si
# elles sont périmées.
#
#   outils/demo.sh [--scenario <fichier>] [--base <url>] [--forcer] [--verifier-seulement]
#
# 1. contrôle la plage fictive de tout le scénario (PROJET.md § 4) : courriels en @example.org/.com/.net, coordonnées
#    sous com.example / org.example, adresses vers example.* ou la pile ; un identifiant hors plage refuse tout ;
# 2. périmée si le scénario a changé, si la base a été recréée, ou si le contrôle du scénario échoue : alors chaque étape
#    est rejouée par l'API (« deja » : codes qui disent que la donnée existe déjà, acceptés) ;
# 3. écrit le tampon .etat/demo/<projet>.json.
# Code 0 : démonstration à jour ; 1 : la cause (identifiant hors plage, étape refusée par l'application…).
. "$(dirname "$0")/lib.sh"

SCENARIO="$OUTILS/demo/scenario.json"; BASE=""; FORCER=0; VERIF=0
while (($#)); do
  case "$1" in
    --scenario) SCENARIO="$(realpath "$2")"; shift ;;
    --base) BASE="$2"; shift ;;
    --forcer) FORCER=1 ;;
    --verifier-seulement) VERIF=1 ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -f "$SCENARIO" ]] || echec "scénario introuvable : $SCENARIO"
BASE="${BASE:-http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)}"
p="$(projet)"
ETAT="$DEPLOIEMENT/.etat/demo"; mkdir -p "$ETAT"
volume_cree="$(docker volume inspect -f '{{.CreatedAt}}' "${p}_postgres" 2>/dev/null || echo aucun)"

HANGAR_DEMO_U="$(valeur_env HANGAR_DEMO_UTILISATEUR)" HANGAR_DEMO_M="$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
python3 - "$SCENARIO" "$BASE" "$ETAT/$p.json" "$volume_cree" "$FORCER" "$VERIF" <<'PY'
import base64, hashlib, json, os, re, sys, urllib.request, urllib.error
scenario, base, tampon, volume, forcer, verif = sys.argv[1], sys.argv[2].rstrip("/"), sys.argv[3], sys.argv[4], sys.argv[5] == "1", sys.argv[6] == "1"
def dire(m): print(f"[demo] {m}", file=sys.stderr)
brut = open(scenario, "rb").read()
sc = json.loads(brut)

# 1. Plage fictive
DOMAINES = re.compile(r"(^|\.)example\.(org|com|net)$")
fautes = []
def parcourir(v, ou):
    if isinstance(v, dict):
        for k, x in v.items(): parcourir(x, f"{ou}.{k}")
    elif isinstance(v, list):
        for i, x in enumerate(v): parcourir(x, f"{ou}[{i}]")
    elif isinstance(v, str):
        for dom in re.findall(r"[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})", v):
            if not DOMAINES.search(dom.lower()): fautes.append(f"{ou} : courriel hors plage (domaine {dom})")
        for h in re.findall(r"[a-z][a-z0-9+.-]*://([^/:\s\"']+)", v):
            if not (DOMAINES.search(h.lower()) or h in ("localhost", "127.0.0.1")): fautes.append(f"{ou} : adresse hors plage ({h})")
        for g in re.findall(r"\b((?:com|org|net|be|fr|io)\.[a-z][a-z0-9_-]*)(?:[.:][A-Za-z0-9_.:-]*)?", v):
            if g not in ("com.example", "org.example", "net.example"): fautes.append(f"{ou} : coordonnée hors plage ({g}…)")
parcourir(sc, "scenario")
if fautes:
    for f in fautes: dire("ERREUR : " + f)
    dire("ERREUR : identifiant(s) hors de la plage fictive : rien n'a été envoyé"); sys.exit(1)
dire("OK : plage fictive respectée")

auth = "Basic " + base64.b64encode(f"{os.environ['HANGAR_DEMO_U']}:{os.environ['HANGAR_DEMO_M']}".encode()).decode()
def appel(e):
    corps = json.dumps(e["corps"]).encode() if "corps" in e else None
    r = urllib.request.Request(base + e["chemin"], data=corps, method=e["methode"],
                               headers={"Authorization": auth, "Content-Type": "application/json", "Accept": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=15) as rep: return rep.status
    except urllib.error.HTTPError as x: return x.code
    except Exception as x: return f"injoignable ({type(x).__name__})"

# 2. Périmée ?
empreinte = hashlib.sha256(brut).hexdigest()
ancien = json.load(open(tampon)) if os.path.isfile(tampon) else {}
raisons = []
if forcer: raisons.append("--forcer")
if ancien.get("empreinte") != empreinte: raisons.append("scénario nouveau ou modifié")
if ancien.get("base") != volume: raisons.append("base recréée")
c = sc.get("controle")
if c:
    s = appel(c)
    if s not in c["attendu"]: raisons.append(f"contrôle {c['methode']} {c['chemin']} → {s}")
if not raisons:
    dire("OK : démonstration à jour"); sys.exit(0)
if verif:
    dire("ERREUR : démonstration périmée : " + "; ".join(raisons)); sys.exit(1)
dire("recréation : " + "; ".join(raisons))
for e in sc["etapes"]:
    s = appel(e)
    if s in e["attendu"]: dire(f"OK : {e['nom']} ({s})")
    elif s in e.get("deja", []): dire(f"OK : {e['nom']} (existe déjà, {s})")
    else: dire(f"ERREUR : {e['nom']} : {e['methode']} {e['chemin']} → {s}, attendu {e['attendu']}"); sys.exit(1)
json.dump({"empreinte": empreinte, "base": volume, "adresse": base}, open(tampon, "w"))
dire("OK : démonstration recréée par l'application")
PY
