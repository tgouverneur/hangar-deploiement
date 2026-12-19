#!/usr/bin/env bash
# [sauvegarder] Tout l'état et le travail non livré sont à l'abri, après contrôle de confidentialité ; le dossier
# d'analyse est envoyé à son dépôt distant.
#
#   outils/sauvegarder.sh [--etat] [--sans-analyse]
#
# Pour chaque copie de la racine (hangar-analysis, hangar-*, lots/*/*) :
# 1. [confidentialite] sur la copie : en défaut, elle n'est pas envoyée (le reste continue ; code 1 à la fin) ;
# 2. travail non commité (fichiers suivis et nouveaux non ignorés) : instantané commité hors de la branche (index
#    temporaire ; l'arbre de travail et la branche ne bougent pas), envoyé vers origin
#    refs/heads/sauvegarde/<lot ou ref>/<branche> ;
# 3. branche socle/* ou vague/* d'un lot en avance : envoyée telle quelle (jamais main, sauf hangar-analysis) ;
# 4. hangar-analysis : main envoyée à origin s'il existe (sauf --sans-analyse).
# --etat : en plus, base PostgreSQL (pg_dump) et volumes de stockage de la pile lancée, dans <racine>/.sauvegardes/.
# Code 0 : tout est à l'abri ; 1 : la liste de ce qui ne l'est pas.
. "$(dirname "$0")/lib.sh"

ETAT=0; ANALYSE=1
while (($#)); do
  case "$1" in
    --etat) ETAT=1 ;;
    --sans-analyse) ANALYSE=0 ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
manques=()
copies=()
for c in "$HANGAR_RACINE"/hangar-analysis "$HANGAR_RACINE"/hangar-* "$HANGAR_RACINE"/lots/*/*; do
  [[ -d "$c/.git" ]] && copies+=("$c")
done
mapfile -t copies < <(printf '%s\n' "${copies[@]}" | sort -u)

for c in "${copies[@]}"; do
  nom="${c#"$HANGAR_RACINE"/}"
  git -C "$c" remote get-url origin >/dev/null 2>&1 || { manques+=("$nom : pas de dépôt distant origin"); continue; }
  if ! "$OUTILS/confidentialite.sh" "$c" >/dev/null 2>&1; then
    manques+=("$nom : contrôle de confidentialité en défaut (outils/confidentialite.sh $c) : non envoyé"); continue
  fi
  branche="$(git -C "$c" branch --show-current)"
  # Travail non commité : instantané hors branche.
  if [[ -n "$(git -C "$c" status --porcelain)" ]]; then
    idx="$(mktemp)"; rm -f "$idx"
    if git -C "$c" rev-parse -q --verify HEAD >/dev/null; then
      GIT_INDEX_FILE="$idx" git -C "$c" read-tree HEAD; parent=(-p HEAD)
    else parent=(); fi
    GIT_INDEX_FILE="$idx" git -C "$c" add -A
    arbre="$(GIT_INDEX_FILE="$idx" git -C "$c" write-tree)"; rm -f "$idx"
    instant="$(git -C "$c" -c user.name="sauvegarde" -c user.email="sauvegarde@example.org" commit-tree "$arbre" "${parent[@]}" \
      -m "Sauvegarde du travail non commité de $nom ($(date -Iseconds))")"
    cible="refs/heads/sauvegarde/${nom//\//-}/${branche:-detachee}"
    if timeout 120 git -C "$c" push -q -f origin "$instant:$cible"; then ok "$nom : travail non commité → $cible"
    else manques+=("$nom : envoi de l'instantané impossible"); continue; fi
  fi
  # Branche de lot en avance.
  if [[ "$nom" == lots/* && "$branche" =~ ^(socle|vague)/ ]]; then
    if timeout 120 git -C "$c" push -q origin "$branche"; then ok "$nom : $branche envoyée"
    else manques+=("$nom : envoi de $branche impossible"); fi
  fi
  if [[ "$nom" == hangar-analysis ]] && ((ANALYSE)); then
    if timeout 120 git -C "$c" push -q origin "${branche:-main}"; then ok "$nom : ${branche:-main} envoyée"
    else manques+=("$nom : envoi au dépôt distant impossible"); fi
  fi
done

if ((ETAT)); then
  p="$(projet)"; dest="$HANGAR_RACINE/.sauvegardes/$p-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$dest"
  if compose ps --status running --services 2>/dev/null | grep -qx postgres; then
    if compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > "$dest/postgres.dump"; then
      ok "base de $p → $dest/postgres.dump"
    else manques+=("base de $p : pg_dump en échec"); fi
  else info "pile $p arrêtée : base non sauvegardée"; fi
  for v in stockage-fichier minio; do
    docker volume inspect "${p}_$v" >/dev/null 2>&1 || continue
    if docker run --rm -v "${p}_$v:/v:ro" -v "$dest:/d" "$IMG_ALPINE" tar -czf "/d/$v.tar.gz" -C /v . ; then
      ok "volume ${p}_$v → $dest/$v.tar.gz"
    else manques+=("volume ${p}_$v : archive en échec"); fi
  done
fi

if ((${#manques[@]})); then for m in "${manques[@]}"; do erreur "$m"; done; echec "${#manques[@]} élément(s) pas à l'abri"; fi
ok "${#copies[@]} copie(s) à l'abri"
