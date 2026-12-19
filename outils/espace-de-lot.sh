#!/usr/bin/env bash
# [espace-de-lot] Chaque lot a sa copie de travail et sa branche ; relancé, il retrouve l'existant.
#
#   outils/espace-de-lot.sh <lot> <dépôt>… [--branche <b>] [--depuis <branche de départ>]
#   outils/espace-de-lot.sh <lot> <dépôt>… --lecture <branche>     copie en lecture (tête détachée sur origin/<branche>,
#                                                                   par exemple le contrat d'un autre lot ; mise à jour à chaque relance)
#
# Pour chaque dépôt : <racine>/lots/<lot>/<dépôt>, cloné depuis HANGAR_GIT_BASE s'il manque, sur la branche
# socle/<lot> par défaut (créée depuis --depuis, défaut main, ou reprise de origin si elle y existe). Le lot est inscrit
# dans .git/hangar-lot. Relancé : retrouve la copie et la branche, sans rien écraser (fetch seulement).
# Refusé (deux lots dans le même espace) : une copie inscrite à un autre lot ; une branche déjà tenue par la copie d'un
# autre lot ; une copie existante sur une autre branche.
# Affiche le chemin de chaque copie (stdout). Code 0 : prêt ; 1 : refus nommé.
. "$(dirname "$0")/lib.sh"

lot="${1:-}"; shift || true
depots=(); BRANCHE=""; DEPUIS="main"; LECTURE=""
while (($#)); do
  case "$1" in
    --branche) BRANCHE="$2"; shift ;;
    --depuis) DEPUIS="$2"; shift ;;
    --lecture) LECTURE="$2"; shift ;;
    -*) echec "option inconnue : $1" ;;
    *) depots+=("$1") ;;
  esac
  shift
done
[[ "$lot" =~ ^[a-z0-9-]+$ ]] || echec "usage : espace-de-lot.sh <lot> <dépôt>… [--branche b] [--depuis b]"
((${#depots[@]})) || echec "aucun dépôt donné"
BRANCHE="${BRANCHE:-socle/$lot}"
LOTS="$HANGAR_RACINE/lots"

for depot in "${depots[@]}"; do
  [[ "$depot" =~ ^[a-z0-9-]+$ ]] || echec "nom de dépôt invalide : $depot"
  dir="$LOTS/$lot/$depot"
  if [[ -n "$LECTURE" ]]; then
    if [[ -d "$dir/.git" ]]; then
      inscrit="$(cat "$dir/.git/hangar-lot" 2>/dev/null || true)"
      [[ "$inscrit" == "$lot (lecture)" ]] || echec "$dir n'est pas la copie en lecture du lot « $lot » (inscrit : ${inscrit:-rien})"
      [[ -z "$(git -C "$dir" status --porcelain)" ]] || echec "$dir : copie en lecture modifiée : rien n'est changé"
      timeout 120 git -C "$dir" fetch -q origin || echec "$depot : fetch impossible"
    else
      [[ -e "$dir" ]] && echec "$dir existe mais n'est pas une copie git"
      mkdir -p "$(dirname "$dir")"
      timeout 300 git clone -q "$HANGAR_GIT_BASE/$depot.git" "$dir" || echec "$depot : clonage impossible"
    fi
    git -C "$dir" checkout -q --detach "origin/$LECTURE" || echec "$depot : branche $LECTURE absente de origin"
    printf '%s (lecture)\n' "$lot" > "$dir/.git/hangar-lot"
    info "$depot : copie en lecture de $LECTURE ($(git -C "$dir" rev-parse --short HEAD))"
    printf '%s\n' "$dir"; continue
  fi
  # Une autre copie (autre lot) tient-elle déjà cette branche de ce dépôt ?
  for autre in "$LOTS"/*/"$depot"; do
    [[ -d "$autre/.git" && "$autre" != "$dir" ]] || continue
    autre_lot="$(cat "$autre/.git/hangar-lot" 2>/dev/null || basename "$(dirname "$autre")")"
    if [[ "$(git -C "$autre" branch --show-current)" == "$BRANCHE" && "$autre_lot" != "$lot" ]]; then
      echec "$depot : la branche $BRANCHE est déjà l'espace du lot « $autre_lot » ($autre) : deux lots dans le même espace"
    fi
  done
  if [[ -d "$dir/.git" ]]; then
    inscrit="$(cat "$dir/.git/hangar-lot" 2>/dev/null || true)"
    [[ -z "$inscrit" || "$inscrit" == "$lot" ]] || echec "$dir est l'espace du lot « $inscrit », pas de « $lot »"
    actuelle="$(git -C "$dir" branch --show-current)"
    [[ "$actuelle" == "$BRANCHE" ]] || echec "$dir est sur la branche « ${actuelle:-détachée} », attendu « $BRANCHE » : rien n'est changé"
    timeout 120 git -C "$dir" fetch -q origin 2>/dev/null || info "$depot : fetch impossible (hors ligne ?) : copie locale gardée"
    printf '%s\n' "$lot" > "$dir/.git/hangar-lot"
    info "$depot : espace retrouvé ($BRANCHE, $(git -C "$dir" status --porcelain | wc -l) modification(s) locale(s))"
  else
    [[ -e "$dir" ]] && echec "$dir existe mais n'est pas une copie git"
    mkdir -p "$(dirname "$dir")"
    timeout 300 git clone -q "$HANGAR_GIT_BASE/$depot.git" "$dir" || echec "$depot : clonage impossible"
    if git -C "$dir" rev-parse -q --verify "origin/$BRANCHE" >/dev/null; then
      git -C "$dir" checkout -q -B "$BRANCHE" "origin/$BRANCHE"
    elif git -C "$dir" rev-parse -q --verify "origin/$DEPUIS" >/dev/null; then
      git -C "$dir" checkout -q -b "$BRANCHE" "origin/$DEPUIS"
    else
      git -C "$dir" checkout -q --orphan "$BRANCHE" 2>/dev/null || git -C "$dir" checkout -q -b "$BRANCHE"
    fi
    printf '%s\n' "$lot" > "$dir/.git/hangar-lot"
    info "$depot : espace créé ($BRANCHE)"
  fi
  printf '%s\n' "$dir"
done
