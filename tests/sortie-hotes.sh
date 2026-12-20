#!/usr/bin/env bash
# Test : le mandataire « sortie » applique la liste des hôtes distants ajoutés par un administrateur (RG-SOCLE-132,
# Q-SOCLE-003), en plus de sortie/autorises.txt (D-003). Sans accès à l'extérieur : un hôte refusé reçoit 403 du
# mandataire ; un hôte permis est laissé passer (le mandataire tente alors la connexion, qui échoue faute de réseau :
# tout code sauf 403). Le fichier est celui qu'écrivent les serveurs (HANGAR_PROXY_REMOTE_HOSTS_FILE).
#   - hôte ajouté : passe ; son sous-domaine, non ; un hôte jamais ajouté : 403 ;
#   - hôte retiré du fichier : 403 au plus tard 5 s plus tard (cache de l'aide).
# Tout ce qui est lancé est supprimé en sortant.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
id="essai-sortie-$$"; dossier="$(mktemp -d)"
nettoyer() {
  docker rm -f "$id" >/dev/null 2>&1 || true
  docker network rm "$id" >/dev/null 2>&1 || true
  docker image rm "$id:essai" >/dev/null 2>&1 || true
  rm -rf "$dossier"
}
trap nettoyer EXIT
chmod 755 "$dossier"
printf 'charts.example.org\n' > "$dossier/remote-hosts.txt"
chmod 644 "$dossier/remote-hosts.txt"
docker build -q -t "$id:essai" "$d/sortie" >/dev/null
docker network create --internal "$id" >/dev/null
docker run -d --name "$id" --network "$id" -v "$dossier:/var/lib/hangar-sortie:ro" "$id:essai" >/dev/null
for _ in $(seq 1 30); do
  docker exec "$id" nc -z 127.0.0.1 3128 2>/dev/null && break
  sleep 1
done
code() {
  docker run --rm --network "$id" --entrypoint curl "$IMG_NGINX" -s -o /dev/null -m 10 -x "http://$id:3128" \
    -w '%{http_code}' "$1" 2>/dev/null || true
}
echec_test() { echo "$*" >&2; exit 1; }
c="$(code http://charts.example.org/index.yaml)"
[[ "$c" != 403 ]] || echec_test "hôte ajouté refusé par la sortie ($c)"
c="$(code http://sous.charts.example.org/index.yaml)"
[[ "$c" == 403 ]] || echec_test "sous-domaine d'un hôte ajouté non refusé ($c)"
c="$(code http://example.com/)"
[[ "$c" == 403 ]] || echec_test "hôte jamais ajouté non refusé ($c)"
: > "$dossier/remote-hosts.txt"
sleep 6
c="$(code http://charts.example.org/index.yaml)"
[[ "$c" == 403 ]] || echec_test "hôte retiré encore permis après 6 s ($c)"
echo "sortie : hôtes ajoutés suivis (ajouté permis, sous-domaine et inconnu refusés, retrait vu en 5 s)"
