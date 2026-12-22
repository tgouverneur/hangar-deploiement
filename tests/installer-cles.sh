#!/usr/bin/env bash
# Test : fichier de clés des secrets d'une pile (RG-SECURITE-122, [installer]), sans Docker ni réseau. Le fichier
# secrets/keys.json appartient à la pile, pas à la copie de hangar-deploiement : une copie est gardée dans
# <racine>/.piles/<pile>/keys.json. Le clonage des dépôts qui suit échoue exprès (dépôts absents) : on ne regarde que les clés.
#   - positif : pile neuve : fichier créé, copie gardée (droits 600, dossier 700) ;
#   - positif : autre copie de hangar-deploiement, sans fichier, même pile : le fichier de la pile est repris, en 0644
#     (lisible par l'utilisateur du conteneur, uid différent) ;
#   - négatif : autre copie dont le fichier diffère : refus, rien n'est lancé, fichier de la pile inchangé.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
echec_test() { echo "$*" >&2; exit 1; }
copie() {  # copie de hangar-deploiement sans clés ni état
  mkdir -p "$t/racine/$1"
  tar -C "$d" --exclude=./secrets --exclude=./.etat --exclude=./preuves --exclude=./.git --exclude=./.env -cf - . \
    | tar -C "$t/racine/$1" -xf -
}
installer() {  # $1 : copie ; sortie dans $t/sortie ; code rendu
  (cd "$t/racine/$1" && HANGAR_RACINE="$t/racine" HANGAR_PROJET=essai-cles HANGAR_GIT_BASE="$t/nulle-part" \
    HANGAR_BACKEND_DIR=../absent-b HANGAR_FRONTEND_DIR=../absent-f outils/installer.sh --sans-maj >"$t/sortie" 2>&1)
}
mkdir -p "$t/racine/hangar-analysis"
memo="$t/racine/.piles/essai-cles/keys.json"

copie a; installer a || true
[[ -f "$t/racine/a/secrets/keys.json" ]] || echec_test "positif : fichier non créé ($(cat "$t/sortie"))"
cmp -s "$t/racine/a/secrets/keys.json" "$memo" || echec_test "positif : copie de la pile non gardée"
[[ "$(stat -c %a "$memo")" == 600 && "$(stat -c %a "$(dirname "$memo")")" == 700 ]] || echec_test "positif : droits de la copie"

copie b; installer b || true
grep -q "repris de la pile essai-cles" "$t/sortie" || echec_test "positif : fichier de la pile non repris ($(cat "$t/sortie"))"
cmp -s "$t/racine/b/secrets/keys.json" "$memo" || echec_test "positif : fichier repris différent"
[[ "$(stat -c %a "$t/racine/b/secrets/keys.json")" == 644 ]] || echec_test "positif : fichier repris illisible par le conteneur (droits $(stat -c %a "$t/racine/b/secrets/keys.json"), 644 attendu)"

copie c; mkdir -p "$t/racine/c/secrets"; echo '{"active": "k1", "keys": [{"id": "k1", "key": "autre"}]}' > "$t/racine/c/secrets/keys.json"
avant="$(sha256sum < "$memo")"
if installer c; then echec_test "négatif : fichier différent accepté"; fi
grep -q "diffère du fichier de clés de la pile" "$t/sortie" || echec_test "négatif : refus non dit ($(cat "$t/sortie"))"
grep -q "clonage" "$t/sortie" && echec_test "négatif : l'installation a continué"
[[ "$(sha256sum < "$memo")" == "$avant" ]] || echec_test "négatif : fichier de la pile modifié"
echo "installer-cles : 3 essais OK"
