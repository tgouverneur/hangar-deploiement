#!/usr/bin/env bash
# [publier] Ne publie qu'une version installée, saine, isolée et contrôlée ; pose la même étiquette sur tous les dépôts.
#
#   outils/publier.sh <X.Y.Z> [--pousser] [--attente <s>]
#
# Dépôts : <racine>/hangar-backend, hangar-frontend, hangar-contrats, hangar-deploiement (copies de référence, main).
# Préalables : chaque dépôt sur main, sans modification, à jour avec origin/main ; l'étiquette vX.Y.Z absente partout.
# Contrôles, enchaînés (le premier en défaut arrête tout) : [confidentialite] (4 dépôts et le dossier d'analyse),
# [controler] tout, [installer], [sante], [isolement] --dynamique, [rejouer-preuves].
# Puis l'étiquette annotée vX.Y.Z sur la tête de main de chaque dépôt (toutes ou aucune), poussée avec --pousser.
# Code 0 : publié ; 1 : rien n'est étiqueté, la cause est nommée.
. "$(dirname "$0")/lib.sh"

version="${1:-}"; shift || true
POUSSER=0; ATTENTE=300
while (($#)); do
  case "$1" in
    --pousser) POUSSER=1 ;;
    --attente) ATTENTE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || echec "usage : publier.sh <X.Y.Z> [--pousser]"
etiquette="v$version"
REF="$HANGAR_RACINE/hangar-deploiement/outils"
[[ -x "$REF/installer.sh" ]] || echec "copie de référence de hangar-deploiement absente ($HANGAR_RACINE/hangar-deploiement)"

# Préalables
chemins=()
for d in "${DEPOTS_APPLICATION[@]}"; do
  r="$HANGAR_RACINE/$d"; chemins+=("$r")
  [[ -d "$r/.git" ]] || echec "$d : copie de référence absente ($r)"
  [[ "$(git -C "$r" branch --show-current)" == main ]] || echec "$d : pas sur main"
  [[ -z "$(git -C "$r" status --porcelain)" ]] || echec "$d : modifications non commitées"
  timeout 120 git -C "$r" fetch -q --tags origin || echec "$d : fetch impossible"
  [[ "$(git -C "$r" rev-parse HEAD)" == "$(git -C "$r" rev-parse origin/main)" ]] || echec "$d : main diffère de origin/main"
  git -C "$r" rev-parse -q --verify "refs/tags/$etiquette" >/dev/null && echec "$d : l'étiquette $etiquette existe déjà"
done
ok "préalables : 4 dépôts sur main, propres, à jour ; $etiquette libre"

# Contrôles
etape() { info "contrôle : $1"; shift; "$@" || echec "contrôle en défaut : rien n'est publié"; }
etape confidentialite "$REF/confidentialite.sh" "${chemins[@]}" "$HANGAR_RACINE/hangar-analysis"
etape controler       "$REF/controler.sh" tout
etape installer       "$REF/installer.sh" --sans-maj --attente "$ATTENTE"
etape sante           "$REF/sante.sh"
etape isolement       "$REF/isolement.sh" --dynamique
etape rejouer-preuves "$REF/rejouer-preuves.sh"

# Étiquettes : toutes ou aucune.
poses=()
for r in "${chemins[@]}"; do
  if git -C "$r" tag -a "$etiquette" -m "Hangar $etiquette" ; then poses+=("$r"); else
    for x in "${poses[@]}"; do git -C "$x" tag -d "$etiquette" >/dev/null; done
    echec "$(basename "$r") : étiquette impossible ; étiquettes retirées"
  fi
done
ok "$etiquette posée sur les 4 dépôts"
if ((POUSSER)); then
  for r in "${chemins[@]}"; do timeout 120 git -C "$r" push -q origin "refs/tags/$etiquette" || echec "$(basename "$r") : envoi de $etiquette impossible"; done
  ok "$etiquette publiée"
fi
