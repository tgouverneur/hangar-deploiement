#!/usr/bin/env bash
# [verrou] Une ressource partagée (démonstration, tests complets, pile « hangar »…) sert à un seul à la fois ;
# l'attente est bornée.
#
#   outils/verrou.sh executer <ressource> [--attente <s>] [--qui <nom>] -- <commande…>   (préféré : rendu à la fin)
#   outils/verrou.sh prendre  <ressource> [--attente <s>] [--qui <nom>]                    (garde le verrou)
#   outils/verrou.sh rendre   <ressource> [--qui <nom>]
#   outils/verrou.sh etat     [<ressource>]
#
# Verrous dans <racine>/.verrous/<ressource>.d (création atomique), avec le preneur et l'heure. Attente par défaut :
# 600 s ; au-delà, échec clair qui nomme le preneur. « rendre » refuse un verrou pris par un autre.
# Codes : 0 pris / rendu / commande réussie ; 1 occupé au-delà de l'attente, ou refus ; sinon le code de la commande.
. "$(dirname "$0")/lib.sh"

action="${1:-}"; ressource="${2:-}"
[[ "$action" =~ ^(executer|prendre|rendre|etat)$ ]] || echec "usage : verrou.sh executer|prendre|rendre|etat <ressource> …"
shift; [[ "$action" == etat && -z "$ressource" ]] || shift
ATTENTE=600; QUI="${HANGAR_AGENT:-$(whoami)@$(hostname -s):$$}"; cmd=()
while (($#)); do
  case "$1" in
    --attente) ATTENTE="$2"; shift ;;
    --qui) QUI="$2"; shift ;;
    --) shift; cmd=("$@"); break ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
DOSSIER="$HANGAR_RACINE/.verrous"; mkdir -p "$DOSSIER"
[[ -z "$ressource" || "$ressource" =~ ^[a-z0-9._-]+$ ]] || echec "nom de ressource invalide : $ressource"
v="$DOSSIER/$ressource.d"

preneur() { cat "$v/preneur" 2>/dev/null || echo "inconnu"; }
prendre() {
  local limite=$(( $(date +%s) + ATTENTE )) annonce=0
  while ! mkdir "$v" 2>/dev/null; do
    if [[ "$(preneur)" == "$QUI "* ]]; then ok "$ressource : déjà pris par $QUI"; return 0; fi
    if (( $(date +%s) >= limite )); then
      erreur "$ressource occupé par $(preneur) ; attente de ${ATTENTE}s dépassée"; return 1
    fi
    ((annonce)) || { info "$ressource occupé par $(preneur) : attente (au plus ${ATTENTE}s)"; annonce=1; }
    sleep 2
  done
  printf '%s %s\n' "$QUI" "$(date -Iseconds)" > "$v/preneur"
  ok "$ressource pris par $QUI"
}
rendre() {
  [[ -d "$v" ]] || { ok "$ressource déjà libre"; return 0; }
  [[ "$(preneur)" == "$QUI "* ]] || { erreur "$ressource est tenu par $(preneur), pas par $QUI : non rendu"; return 1; }
  rm -rf "$v"; ok "$ressource rendu"
}

case "$action" in
  prendre) prendre ;;
  rendre) rendre ;;
  etat)
    shopt -s nullglob
    for d in "$DOSSIER"/${ressource:-*}.d; do printf '%s : %s\n' "$(basename "$d" .d)" "$(cat "$d/preneur" 2>/dev/null)"; done ;;
  executer)
    ((${#cmd[@]})) || echec "executer : commande absente (après --)"
    prendre || exit 1
    trap 'rendre >/dev/null 2>&1 || true' EXIT INT TERM
    set +e; "${cmd[@]}"; code=$?; set -e
    exit "$code" ;;
esac
