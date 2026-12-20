#!/usr/bin/env bash
# Test : mise à jour d'une copie de dépôt par [installer] (maj_depot, outils/lib.sh), sur des dépôts nus locaux, sans
# réseau : un serveur qui embarque les contrats en sous-module.
#   - positif : main avance et change de commit de contrats : la copie et son sous-module suivent ;
#   - positif : copie dont le sous-module a été laissé en retard (git pull fait à la main) : rattrapée, pas « modifiée » ;
#   - négatif : vraie modification locale : rien n'est touché, code 2 ; autre branche : idem.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
g() { git -c user.name=essai -c user.email=essai@example.org -c protocol.file.allow=always "$@"; }
echec_test() { echo "$*" >&2; exit 1; }
cd "$t"
g init -q --bare -b main contrats.git && g init -q --bare -b main backend.git
g clone -q contrats.git c && (cd c && echo v1 > api.yaml && g add . && g commit -qm v1 && g push -q origin main)
g clone -q backend.git b && (cd b && g submodule -q add "$t/contrats.git" contrats && g commit -qm init && g push -q origin main)
g clone -q --recurse-submodules backend.git copie 2>/dev/null
contrats_de() { cat "$1/contrats/api.yaml"; }
avancer() {  # nouveau commit de contrats, désigné par le serveur
  (cd c && echo "$1" > api.yaml && g commit -qam "$1" && g push -q origin main)
  (cd b && g -C contrats pull -q origin main && g add contrats && g commit -qm "contrats $1" && g push -q origin main)
}
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always

avancer v2
maj_depot "$t/copie" 2>/dev/null || echec_test "positif : mise à jour refusée"
[[ "$(contrats_de copie)" == v2 ]] || echec_test "positif : sous-module non suivi ($(contrats_de copie))"

avancer v3
g -C copie pull -q --ff-only   # pull à la main, sans les sous-modules : sous-module en retard
[[ "$(contrats_de copie)" == v2 ]] || echec_test "préparation : sous-module déjà à jour"
maj_depot "$t/copie" 2>/dev/null || echec_test "positif : copie au sous-module en retard non rattrapée"
[[ "$(contrats_de copie)" == v3 ]] || echec_test "positif : sous-module en retard non rattrapé ($(contrats_de copie))"

avancer v4
echo local > copie/LOCAL.txt
code=0; maj_depot "$t/copie" 2>/dev/null || code=$?
[[ "$code" == 2 ]] || echec_test "négatif : modification locale non refusée (code $code)"
[[ "$(contrats_de copie)" == v3 && -f copie/LOCAL.txt ]] || echec_test "négatif : la copie modifiée a été touchée"
rm copie/LOCAL.txt
g -C copie checkout -q -b autre
code=0; maj_depot "$t/copie" 2>/dev/null || code=$?
[[ "$code" == 2 ]] || echec_test "négatif : autre branche non refusée (code $code)"
echo "installer : main et sous-module suivis, sous-module en retard rattrapé ; copie modifiée ou autre branche laissée"
