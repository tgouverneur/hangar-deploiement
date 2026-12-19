#!/usr/bin/env bash
# [rejouer-preuves] Chaque fonction livrée est rejouée de bout en bout, contre la pile (ou un serveur donné).
#
#   outils/rejouer-preuves.sh [--fonction F-…]… [--base <url>] [--preuves <dossier>] [--analyse <dossier>]
#
# Fonctions rejouées : toutes celles dont l'état est « livree » dans hangar-analysis/modules/*/fonctions.jsonl, plus
# celles données par --fonction. Preuves : <preuves>/<F-…>/*.hurl (défaut : hangar-deploiement/preuves), jouées par Hurl,
# qui envoie les requêtes et vérifie les réponses. Aucun résultat enregistré n'est cru : tout est rejoué.
# Refusé : une fonction livrée sans preuve ; une preuve sans réponse attendue (« HTTP <code> ») ou sans [Asserts] ;
# une preuve dont une assertion échoue. Identifiants : HANGAR_DEMO_UTILISATEUR / HANGAR_DEMO_MOT_DE_PASSE (.env),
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

defauts=()
for f in "${fonctions[@]}"; do
  shopt -s nullglob; preuves=("$PREUVES/$f"/*.hurl); shopt -u nullglob
  if ((${#preuves[@]} == 0)); then defauts+=("$f : aucune preuve ($PREUVES/$f/*.hurl)"); continue; fi
  for p in "${preuves[@]}"; do
    nom="$f/$(basename "$p")"
    if ! grep -qE '^HTTP [0-9]{3}' "$p" || ! grep -q '^\[Asserts\]' "$p"; then
      defauts+=("$nom : preuve sans réponse attendue ou sans [Asserts] (résultat non vérifié)"); continue
    fi
    if docker run --rm --network host -v "$(dirname "$p"):/p:ro" "$IMG_HURL" --test \
         --variable "base=$BASE" --variable "utilisateur=$(valeur_env HANGAR_DEMO_UTILISATEUR)" \
         --secret "mot_de_passe=$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" "/p/$(basename "$p")" >&2; then
      ok "$nom"
    else
      defauts+=("$nom : rejouée, en échec")
    fi
  done
done
if ((${#defauts[@]})); then for d in "${defauts[@]}"; do erreur "$d"; done; echec "${#defauts[@]} preuve(s) en défaut"; fi
ok "${#fonctions[@]} fonction(s) rejouée(s) de bout en bout"
