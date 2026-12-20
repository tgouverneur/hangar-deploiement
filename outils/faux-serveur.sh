#!/usr/bin/env bash
# Faux serveur tiré du contrat (partie de [verifier-contrat]) : Prism, en arrière-plan, sur 127.0.0.1.
#
#   outils/faux-serveur.sh lancer <module> [--port <p>] [--contrats <dossier>]   (défaut port 4010 ; ex. module : commun)
#   outils/faux-serveur.sh arreter <module>
#
# Le contrat est regroupé (Redocly) puis servi sous /api/v1 comme le vrai serveur. Code 0 quand il répond.
. "$(dirname "$0")/lib.sh"

action="${1:-}"; module="${2:-}"; shift 2 || true
[[ "$action" =~ ^(lancer|arreter)$ && -n "$module" ]] || echec "usage : faux-serveur.sh lancer|arreter <module> [--port p] [--contrats d]"
PORT=4010; CONTRATS="$HANGAR_RACINE/hangar-contrats"
while (($#)); do
  case "$1" in
    --port) PORT="$2"; shift ;;
    --contrats) CONTRATS="$(realpath "$2")"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
nom="hangar-faux-serveur-$module"
if [[ "$action" == arreter ]]; then docker rm -f "$nom" >/dev/null 2>&1 || true; ok "$nom arrêté"; exit 0; fi

[[ -f "$CONTRATS/$module.yaml" ]] || echec "contrat $CONTRATS/$module.yaml introuvable"
ETAT="$DEPLOIEMENT/.etat/faux-serveur/$module"; mkdir -p "$ETAT"
docker run --rm -u "$(id -u):$(id -g)" -v "$CONTRATS:/spec:ro" -v "$ETAT:/out" -w /spec "$IMG_REDOCLY" \
  bundle "$module.yaml" --ext json -o /out/contrat.json >/dev/null 2>&1 || echec "$module.yaml : regroupement impossible"
# Le faux serveur répond sous /api/v1, comme le vrai : on remplace « servers » par la racine et on préfixe les chemins.
python3 - "$ETAT/contrat.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
base = (d.get("servers") or [{"url": ""}])[0]["url"].rstrip("/")
d["paths"] = {base + k: v for k, v in d.get("paths", {}).items()}
d["servers"] = [{"url": "/"}]
json.dump(d, open(p, "w"))
PY
docker rm -f "$nom" >/dev/null 2>&1 || true
docker run -d --rm --name "$nom" -p "127.0.0.1:$PORT:4010" -v "$ETAT:/in:ro" "$IMG_PRISM" \
  mock -m false -h 0.0.0.0 -p 4010 /in/contrat.json >/dev/null
attendre 90 sh -c "docker logs $nom 2>&1 | grep -q 'Prism is listening'" || { docker logs "$nom" 2>&1 | tail >&2; echec "faux serveur muet"; }
ok "faux serveur $module sur http://127.0.0.1:$PORT/api/v1 (arrêt : outils/faux-serveur.sh arreter $module)"
