#!/usr/bin/env bash
# [rejouer-preuves] Chaque fonction livrée est rejouée de bout en bout, contre la pile (ou un serveur donné).
#
#   outils/rejouer-preuves.sh [--fonction F-…]… [--base <url>] [--preuves <dossier>] [--analyse <dossier>]
#
# Fonctions rejouées : toutes celles dont l'état est « livree » dans hangar-analysis/modules/*/fonctions.jsonl, plus
# celles données par --fonction. Preuves : <preuves>/<F-…>/*.hurl (défaut : hangar-deploiement/preuves), jouées par Hurl,
# qui envoie les requêtes et vérifie les réponses ; et <preuves>/<F-…>/*.spec.ts, preuves d'écran jouées par Playwright
# dans un navigateur (outillage : <preuves>/package.json, playwright.config.ts, aide-ecrans.ts ; npm ci une fois).
# Aucun résultat enregistré n'est cru : tout est rejoué. Variables Hurl : base, mailpit (API de Mailpit de la pile, pour lire
# un courriel envoyé), utilisateur, mot_de_passe, s3_cle et s3_secret (MinIO de la pile ; secrets, masqués).
# Refusé : une fonction livrée sans preuve ; une preuve sans réponse attendue (« HTTP <code> ») ou sans [Asserts] ;
# une preuve d'écran sans expect( ; une preuve dont une assertion échoue. Identifiants : HANGAR_DEMO_UTILISATEUR / HANGAR_DEMO_MOT_DE_PASSE (.env),
# passés en secret (masqués dans les journaux).
# Code 0 : toutes les preuves passent ; 1 : la liste des preuves en défaut.
. "$(dirname "$0")/lib.sh"

PREUVES="$DEPLOIEMENT/preuves"; ANALYSE="$HANGAR_RACINE/hangar-analysis"; BASE=""; demandees=()
while (($#)); do
  case "$1" in
    --fonction) demandees+=("$2"); shift ;;
    --base) BASE="$2"; shift ;;
    --preuves) PREUVES="$(realpath "$2")"; shift ;;
    --analyse) ANALYSE="$(realpath "$2")"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
BASE="${BASE:-http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)}"

mapfile -t livrees < <(cat "$ANALYSE"/modules/*/fonctions.jsonl 2>/dev/null \
  | python3 -c 'import json,sys
for l in sys.stdin:
    l=l.strip()
    if l:
        o=json.loads(l)
        if o.get("etat")=="livree": print(o["id"])' | sort -u)
mapfile -t fonctions < <(printf '%s\n' "${livrees[@]}" "${demandees[@]}" | grep -v '^$' | sort -u)
info "${#livrees[@]} fonction(s) livrée(s), ${#demandees[@]} demandée(s) ; base $BASE"
((${#fonctions[@]})) || { ok "aucune fonction à rejouer"; exit 0; }

# Preuves d'écran : Playwright, installé une fois dans <preuves>/node_modules (npm ci, version figée par package-lock.json).
ecrans_prets=0
ecran() {
  local p="$1"
  if ((ecrans_prets == 0)); then
    [[ -f "$PREUVES/package-lock.json" ]] || { erreur "preuves d'écran : $PREUVES/package-lock.json absent"; return 1; }
    if [[ ! -d "$PREUVES/node_modules/@playwright/test" ]]; then
      docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PREUVES:/p" -w /p "$IMG_PLAYWRIGHT" \
        npm ci --no-audit --no-fund >&2 || { erreur "preuves d'écran : npm ci impossible"; return 1; }
    fi
    ecrans_prets=1
  fi
  docker run --rm --network host -u "$(id -u):$(id -g)" -e HOME=/tmp -e "BASE_URL=$BASE" \
    -e "HANGAR_UTILISATEUR=$(valeur_env HANGAR_DEMO_UTILISATEUR)" -e "HANGAR_MOT_DE_PASSE=$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
    -v "$PREUVES:/p" -w /p "$IMG_PLAYWRIGHT" npx playwright test --config playwright.config.ts "$(basename "$(dirname "$p")")/$(basename "$p")" >&2
}

defauts=()
for f in "${fonctions[@]}"; do
  shopt -s nullglob; preuves=("$PREUVES/$f"/*.hurl); ecrans=("$PREUVES/$f"/*.spec.ts); shopt -u nullglob
  if ((${#preuves[@]} + ${#ecrans[@]} == 0)); then defauts+=("$f : aucune preuve ($PREUVES/$f/*.hurl ou *.spec.ts)"); continue; fi
  for p in "${ecrans[@]}"; do
    nom="$f/$(basename "$p")"
    if ! grep -q 'expect(' "$p"; then defauts+=("$nom : preuve d'écran sans expect( (résultat non vérifié)"); continue; fi
    if ecran "$p"; then ok "$nom"; else defauts+=("$nom : rejouée, en échec"); fi
  done
  for p in "${preuves[@]}"; do
    nom="$f/$(basename "$p")"
    if ! grep -qE '^HTTP [0-9]{3}' "$p" || ! grep -q '^\[Asserts\]' "$p"; then
      defauts+=("$nom : preuve sans réponse attendue ou sans [Asserts] (résultat non vérifié)"); continue
    fi
    if docker run --rm --network host -v "$(dirname "$p"):/p:ro" "$IMG_HURL" --test \
         --variable "base=$BASE" --variable "mailpit=http://127.0.0.1:$(valeur_env HANGAR_PORT_MAILPIT 8025)" \
         --variable "utilisateur=$(valeur_env HANGAR_DEMO_UTILISATEUR)" \
         --secret "mot_de_passe=$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
         --secret "s3_cle=$(valeur_env HANGAR_S3_ACCESS_KEY)" --secret "s3_secret=$(valeur_env HANGAR_S3_SECRET_KEY)" \
         "/p/$(basename "$p")" >&2; then
      ok "$nom"
    else
      defauts+=("$nom : rejouée, en échec")
    fi
  done
done
if ((${#defauts[@]})); then for d in "${defauts[@]}"; do erreur "$d"; done; echec "${#defauts[@]} preuve(s) en défaut"; fi
ok "${#fonctions[@]} fonction(s) rejouée(s) de bout en bout"
