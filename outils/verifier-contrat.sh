#!/usr/bin/env bash
# [verifier-contrat] Le contrat est valide, complet ; les types et le faux serveur s'en déduisent.
#
#   outils/verifier-contrat.sh [--contrats <dossier>] [--analyse <dossier>] [--sans-faux-serveur]
#
# Défauts : <racine>/hangar-contrats et <racine>/hangar-analysis.
# 1. lint Redocly (OpenAPI 3.1, $ref, RFC 9457, exemples conformes, règles de redocly.yaml du dépôt) ;
# 2. complétude : chaque opération porte operationId, x-fonction (F-<MODULE>-nnn, non vide), x-regles, x-droit ; chaque
#    F-… existe dans hangar-analysis/modules/<module>/fonctions.jsonl (dossier en minuscules : F-COQUILLE-004 ->
#    modules/coquille/) et n'y est pas hors-perimetre (seul le module ESSAI, fonction factice du socle, en est dispensé) ;
#    chaque RG-… cité existe dans modules/<module>/regles.md ;
# 3. types TypeScript générés (openapi-typescript) dans .etat/contrats/types/ ;
# 4. faux serveur (Prism) lancé sur chaque contrat de module (et commun.yaml s'il a des opérations) : il doit démarrer.
# Code 0 : contrat bon ; 1 : la liste des défauts (fichier, opération, défaut).
. "$(dirname "$0")/lib.sh"

CONTRATS="$HANGAR_RACINE/hangar-contrats"; ANALYSE="$HANGAR_RACINE/hangar-analysis"; FAUX=1
while (($#)); do
  case "$1" in
    --contrats) CONTRATS="$(realpath "$2")"; shift ;;
    --analyse) ANALYSE="$(realpath "$2")"; shift ;;
    --sans-faux-serveur) FAUX=0 ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -f "$CONTRATS/commun.yaml" ]] || echec "pas de commun.yaml dans $CONTRATS"
[[ -d "$ANALYSE/modules" ]] || echec "dossier d'analyse introuvable : $ANALYSE"
ETAT="$DEPLOIEMENT/.etat/contrats"; rm -rf "$ETAT"; mkdir -p "$ETAT/json" "$ETAT/types"
# Contrats vérifiés : chaque <module>.yaml, et commun.yaml s'il porte des opérations (session…).
modules=()
grep -qE '^paths:' "$CONTRATS/commun.yaml" && modules+=(commun.yaml)
for f in "$CONTRATS"/*.yaml; do
  m="$(basename "$f")"; [[ "$m" == commun.yaml || "$m" == redocly* ]] || modules+=("$m")
done
((${#modules[@]})) || echec "aucune opération : ni contrat de module, ni opération dans commun.yaml ($CONTRATS)"
uidgid="$(id -u):$(id -g)"

# 1. Lint
info "lint Redocly : commun.yaml $(printf '%s\n' "${modules[@]}" | grep -vx commun.yaml | paste -sd' ')"
docker run --rm -u "$uidgid" -v "$CONTRATS:/spec:ro" -w /spec "$IMG_REDOCLY" lint --format=stylish >"$ETAT/lint.txt" 2>&1 \
  || { tail -40 "$ETAT/lint.txt" >&2; echec "lint Redocly en échec"; }
ok "lint Redocly"

# 2. Complétude (sur la forme regroupée en JSON)
for m in "${modules[@]}"; do
  docker run --rm -u "$uidgid" -v "$CONTRATS:/spec:ro" -v "$ETAT/json:/out" -w /spec "$IMG_REDOCLY" \
    bundle "$m" --ext json -o "/out/${m%.yaml}.json" >/dev/null 2>&1 || echec "$m : regroupement impossible"
done
python3 - "$ETAT/json" "$ANALYSE" <<'PY' || echec "contrat incomplet"
import json, os, re, sys
dossier, analyse = sys.argv[1], sys.argv[2]
defauts, nops = [], 0
fonctions, regles = {}, {}
def dossier_du(module):
    # Les dossiers de modules sont en minuscules (modules/coquille pour F-COQUILLE-…).
    return os.path.join(analyse, "modules", module.lower())
def fonctions_du(module):
    if module not in fonctions:
        f = os.path.join(dossier_du(module), "fonctions.jsonl")
        d = {}
        if os.path.isfile(f):
            for l in open(f, encoding="utf-8"):
                l = l.strip()
                if l:
                    o = json.loads(l); d[o.get("id")] = o.get("etat")
        fonctions[module] = d if os.path.isfile(f) else None
    return fonctions[module]
def regles_du(module):
    if module not in regles:
        f = os.path.join(dossier_du(module), "regles.md")
        regles[module] = set(re.findall(r"RG-[A-Z0-9]+-\d{3}", open(f, encoding="utf-8").read())) if os.path.isfile(f) else None
    return regles[module]
for nom in sorted(os.listdir(dossier)):
    doc = json.load(open(os.path.join(dossier, nom)))
    fichier = nom[:-5] + ".yaml"
    for chemin, item in (doc.get("paths") or {}).items():
        for meth, op in item.items():
            if meth not in ("get", "put", "post", "delete", "patch", "head", "options", "trace"):
                continue
            nops += 1
            ou = f"{fichier} {meth.upper()} {chemin}"
            if not op.get("operationId"): defauts.append(f"{ou} : operationId absent")
            for cle in ("x-regles", "x-droit"):
                if cle not in op: defauts.append(f"{ou} : {cle} absent")
            fs = op.get("x-fonction")
            if not isinstance(fs, list) or not fs:
                defauts.append(f"{ou} : opération sans fonction F-… (x-fonction absent ou vide)"); continue
            for fid in fs:
                m = re.fullmatch(r"F-([A-Z0-9]+)-\d{3}", str(fid))
                if not m: defauts.append(f"{ou} : « {fid} » n'est pas une fonction F-<MODULE>-nnn"); continue
                if m.group(1) == "ESSAI": continue  # fonction factice du socle (PHASE-3.md)
                connues = fonctions_du(m.group(1))
                if connues is None: defauts.append(f"{ou} : {fid} : module {m.group(1)} absent de l'analyse")
                elif fid not in connues: defauts.append(f"{ou} : {fid} absente de modules/{m.group(1).lower()}/fonctions.jsonl")
                elif connues[fid] == "hors-perimetre": defauts.append(f"{ou} : {fid} est hors-perimetre")
            for rid in op.get("x-regles") or []:
                m = re.fullmatch(r"RG-([A-Z0-9]+)-\d{3}", str(rid))
                if not m: defauts.append(f"{ou} : « {rid} » n'est pas une règle RG-<MODULE>-nnn"); continue
                if m.group(1) == "ESSAI": continue
                connues = regles_du(m.group(1))
                if connues is None or rid not in connues:
                    defauts.append(f"{ou} : {rid} absente de modules/{m.group(1).lower()}/regles.md")
for d in defauts: print(f"[verifier-contrat] ERREUR : {d}", file=sys.stderr)
print(f"[verifier-contrat] {nops} opérations, {len(defauts)} défaut(s)", file=sys.stderr)
sys.exit(1 if defauts or nops == 0 else 0)
PY
ok "complétude : chaque opération a sa fonction, ses règles et son droit"

# 3. Types
NPM_CACHE="$DEPLOIEMENT/.etat/cache-npm"; mkdir -p "$NPM_CACHE"
for m in "${modules[@]}"; do
  docker run --rm -u "$uidgid" -e HOME=/tmp -e npm_config_cache=/cache -v "$NPM_CACHE:/cache" \
    -v "$ETAT/json:/in:ro" -v "$ETAT/types:/out" "$IMG_NODE" \
    npx -y openapi-typescript@7.4.4 "/in/${m%.yaml}.json" -o "/out/${m%.yaml}.d.ts" >"$ETAT/types-${m%.yaml}.log" 2>&1 \
    || { tail -20 "$ETAT/types-${m%.yaml}.log" >&2; echec "$m : génération des types en échec"; }
done
ok "types générés : $(cd "$ETAT/types" && ls | tr '\n' ' ')"

# 4. Faux serveur
if ((FAUX)); then
  for m in "${modules[@]}"; do
    nom="hangar-outils-prism-$$"
    docker run -d --rm --name "$nom" -v "$ETAT/json:/in:ro" "$IMG_PRISM" mock -m false -h 0.0.0.0 "/in/${m%.yaml}.json" >/dev/null
    if attendre 90 sh -c "docker logs $nom 2>&1 | grep -q 'Prism is listening'"; then
      ok "$m : faux serveur démarré"
      docker rm -f "$nom" >/dev/null
    else
      docker logs "$nom" 2>&1 | tail -10 >&2; docker rm -f "$nom" >/dev/null 2>&1 || true
      echec "$m : le faux serveur ne démarre pas"
    fi
  done
fi
ok "contrat valide et complet ($CONTRATS)"
