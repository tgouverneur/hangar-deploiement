#!/usr/bin/env bash
# Test (RG-SOCLE-057 à RG-SOCLE-059, Q-SOCLE-005) : HTTPS au répartiteur, par outils/https.sh, sur une copie du dépôt
# (le vrai repartiteur/nginx.conf, instances absentes) :
#   - par défaut, rien n'écoute en HTTPS et HTTP ne porte pas HSTS ;
#   - activé : HTTPS répond, avec Strict-Transport-Security: max-age=7776000 (sans includeSubDomains) ; HTTP toujours
#     sans HSTS ; TLS 1.3 accepté ;
#   - --fips : TLS 1.2 seul (TLS 1.3 refusé), suite ECDHE-RSA-AES256-GCM-SHA384 ou -AES128-GCM-SHA256 ;
#   - un certificat illisible est refusé sans rien changer ; desactiver : HTTPS ne répond plus.
# Tout ce qui est lancé est supprimé en sortant.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
id="essai-https-$$"; copie="$(mktemp -d)"
nettoyer() {
  docker rm -f "$id" >/dev/null 2>&1 || true
  docker network rm "$id" >/dev/null 2>&1 || true
  rm -rf "$copie"
}
trap nettoyer EXIT
mkdir -p "$copie/repartiteur"
cp -r "$d/outils" "$copie/"
cp "$d/repartiteur/nginx.conf" "$copie/repartiteur/"
# Pile fictive : outils/https.sh ne recharge que le répartiteur d'une pile qui tourne ; celle-ci n'existe pas.
printf 'HANGAR_PROJET=%s\n' "$id" > "$copie/.env"
cp "$d/docker-compose.yml" "$copie/"
docker network create --internal "$id" >/dev/null
lancer() {
  docker rm -f "$id" >/dev/null 2>&1 || true
  docker run -d --name "$id" --network "$id" --network-alias repartiteur -v "$copie/repartiteur:/etc/nginx/repartiteur:ro" \
    --add-host backend-1:192.0.2.1 --add-host backend-2:192.0.2.1 --add-host frontend-1:192.0.2.1 --add-host frontend-2:192.0.2.1 \
    "$IMG_NGINX" nginx -c /etc/nginx/repartiteur/nginx.conf -g 'daemon off;' >/dev/null
  for _ in $(seq 1 20); do client -fs -o /dev/null http://repartiteur:8080/repartiteur/sante 2>/dev/null && return 0; sleep 1; done
  echec "répartiteur d'essai muet"
}
client() { docker run --rm --network "$id" --entrypoint curl "$IMG_NGINX" -sS -m 5 "$@"; }
fautes=0
attendu() { if [[ "$2" == "$3" ]]; then ok "$1"; else erreur "$1 : obtenu « $2 », attendu « $3 »"; fautes=$((fautes + 1)); fi; }
hsts() { client -k -s -D - -o /dev/null "$@" 2>/dev/null | tr -d '\r' | sed -n 's/^[Ss]trict-[Tt]ransport-[Ss]ecurity: //p'; }

# 1. Défaut : inactif.
lancer
attendu "défaut : HTTP sans HSTS" "$(hsts http://repartiteur:8080/repartiteur/sante)" ""
attendu "défaut : rien n'écoute en HTTPS" "$(client -k -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante 2>/dev/null || true)" "000"

# 2. Activé (certificat autosigné).
bash "$copie/outils/https.sh" activer --nom repartiteur >/dev/null 2>&1 || echec "https.sh activer en échec"
lancer
attendu "activé : HTTPS répond" "$(client -k -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante)" 200
attendu "activé : HSTS 90 jours sans sous-domaines" "$(hsts https://repartiteur:8443/repartiteur/sante)" "max-age=7776000"
attendu "activé : HSTS aussi sur une erreur du répartiteur" "$(hsts https://repartiteur:8443/api/v1/session)" "max-age=7776000"
attendu "activé : HTTP toujours sans HSTS" "$(hsts http://repartiteur:8080/repartiteur/sante)" ""
attendu "activé : TLS 1.3 accepté" "$(client -k --tlsv1.3 -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante)" 200

# 3. Variante FIPS.
bash "$copie/outils/https.sh" activer --fips --nom repartiteur >/dev/null 2>&1 || echec "https.sh activer --fips en échec"
lancer
attendu "FIPS : TLS 1.3 refusé" "$(client -k --tlsv1.3 -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante 2>/dev/null || true)" "000"
attendu "FIPS : TLS 1.2 accepté" "$(client -k --tlsv1.2 --tls-max 1.2 -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante)" 200
suite="$(docker run --rm --network "$id" --entrypoint sh "$IMG_NGINX" -c \
  'echo | openssl s_client -connect repartiteur:8443 -tls1_2 2>/dev/null | sed -n "s/^ *Cipher *: //p"' | head -1)"
case "$suite" in
  ECDHE-RSA-AES256-GCM-SHA384|ECDHE-RSA-AES128-GCM-SHA256) ok "FIPS : suite $suite" ;;
  *) erreur "FIPS : suite « $suite » hors des deux permises"; fautes=$((fautes + 1)) ;;
esac
attendu "FIPS : suite CBC refusée" "$(client -k --tlsv1.2 --tls-max 1.2 --ciphers ECDHE-RSA-AES128-SHA -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante 2>/dev/null || true)" "000"

# 4. Certificat illisible : refusé, la variante FIPS reste en place.
printf 'pas un certificat\n' > "$copie/faux.pem"
if bash "$copie/outils/https.sh" activer --certificat "$copie/faux.pem" --cle "$copie/faux.pem" >/dev/null 2>&1; then
  erreur "certificat illisible accepté"; fautes=$((fautes + 1))
else
  attendu "certificat illisible refusé, rien changé" "$(grep -c 'TLSv1.2;' "$copie/repartiteur/https/ecoute.conf")" 1
fi

# 5. Désactivé.
bash "$copie/outils/https.sh" desactiver >/dev/null 2>&1
lancer
attendu "désactivé : rien n'écoute en HTTPS" "$(client -k -o /dev/null -w '%{http_code}' https://repartiteur:8443/repartiteur/sante 2>/dev/null || true)" "000"

((fautes == 0)) || echec "$fautes contrôle(s) HTTPS en défaut"
ok "HTTPS au répartiteur : inactif par défaut, HSTS, variante FIPS, refus d'un certificat illisible (RG-SOCLE-057 à 059)"
