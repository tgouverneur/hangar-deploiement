#!/usr/bin/env bash
# Test : empreinte de la source d'une image ([installer], outils/lib.sh), sur un dépôt local, sans réseau ni Docker.
#   - positif : même source, même empreinte (image pas reconstruite) ;
#   - négatif : un commit nouveau, une modification non commitée, un fichier nouveau changent l'empreinte du dépôt (« . »)
#     et celle d'un sous-dossier touché ; un commit hors du sous-dossier ne change pas l'empreinte du sous-dossier.
# Défaut corrigé (vérification TRAITEMENTS, rattrapage C, 2026-12-21) : « HEAD:. » n'existe pas pour git ; le commit était
# remplacé par « sans-commit » et un commit nouveau du serveur ne reconstruisait pas son image.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
g() { git -C "$t/r" -c user.name=essai -c user.email=essai@example.org "$@"; }
echec_test() { echo "$*" >&2; exit 1; }
git init -q -b main "$t/r"
mkdir -p "$t/r/sortie"; echo a > "$t/r/a.txt"; echo s > "$t/r/sortie/s.txt"
g add . && g commit -qm un
e1="$(empreinte "$t/r" .)"; s1="$(empreinte "$t/r" sortie)"
[[ "$e1" == "$(empreinte "$t/r" .)" ]] || echec_test "même source, empreintes différentes"
echo b > "$t/r/a.txt"; g commit -qam deux
e2="$(empreinte "$t/r" .)"
[[ "$e2" != "$e1" ]] || echec_test "commit nouveau : empreinte inchangée (l'image ne serait pas reconstruite)"
[[ "$(empreinte "$t/r" sortie)" == "$s1" ]] || echec_test "commit hors de sortie/ : empreinte de sortie/ changée"
echo s2 > "$t/r/sortie/s.txt"; g commit -qam trois
[[ "$(empreinte "$t/r" sortie)" != "$s1" ]] || echec_test "commit dans sortie/ : empreinte de sortie/ inchangée"
e3="$(empreinte "$t/r" .)"
echo c > "$t/r/a.txt"
[[ "$(empreinte "$t/r" .)" != "$e3" ]] || echec_test "modification non commitée : empreinte inchangée"
g checkout -q -- a.txt; echo n > "$t/r/nouveau.txt"
[[ "$(empreinte "$t/r" .)" != "$e3" ]] || echec_test "fichier nouveau : empreinte inchangée"
echo "[installer-empreinte] OK : commit, modification et fichier nouveau changent l'empreinte ; même source, même empreinte"
