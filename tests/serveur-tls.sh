#!/usr/bin/env bash
# Test : le serveur TLS d'essai (Q-COQUILLE-009, serveur-tls/) répond en HTTPS et en LDAPS avec un certificat généré pour
# l'essai, et n'a aucune sortie. Lancé seul sur un réseau Docker interne (aucune route vers l'extérieur), avec l'image et
# la configuration de la pile, et un annuaire d'essai (image OpenLDAP de la pile, en LDAP, alias « openldap ») :
#   - https://serveur-tls/ répond 200 ; sans -k (certificat non approuvé), la connexion est refusée ;
#   - le certificat présenté sur 443 et sur 636 est le même : nom commun et nom alternatif « serveur-tls », autosigné ;
#   - ldaps://serveur-tls (636) répond en LDAP sur TLS : ldapsearch lit les namingContexts de l'annuaire d'essai ;
#   - un nouveau démarrage génère un nouveau certificat (aucun certificat ni clé dans le dépôt) ;
#   - depuis le serveur lui-même, aucune connexion vers l'extérieur ;
#   - la configuration de la pile le laisse sur « interne » seul, sans port publié.
# Tout ce qui est lancé est supprimé en sortant.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
id="essai-serveur-tls-$$"
image="$(awk '/^  serveur-tls:/{f=1} f && /^    image:/{print $2; exit}' "$d/docker-compose.yml")"
ldap="$(awk '/^  openldap:/{f=1} f && /^    image:/{print $2; exit}' "$d/docker-compose.yml")"
[[ -n "$image" && -n "$ldap" ]] || echec "images du serveur TLS ou de l'annuaire introuvables dans docker-compose.yml"
nettoyer() {
  docker rm -f "$id" "$id-ldap" >/dev/null 2>&1 || true
  docker network rm "$id" >/dev/null 2>&1 || true
}
trap nettoyer EXIT
fautes=0
attendu() { if [[ "$2" == "$3" ]]; then ok "$1"; else erreur "$1 : obtenu « $2 », attendu « $3 »"; fautes=$((fautes + 1)); fi; }

docker network create --internal "$id" >/dev/null
docker run -d --name "$id-ldap" --network "$id" --network-alias openldap -e LDAP_ORGANISATION=Hangar \
  -e LDAP_DOMAIN=example.org -e LDAP_ADMIN_PASSWORD="essai-$$" -e LDAP_TLS=false "$ldap" >/dev/null
lancer() {
  docker run -d --name "$id" --network "$id" --network-alias serveur-tls --read-only \
    --tmpfs /run --tmpfs /tmp --tmpfs /var/cache/nginx -v "$d/serveur-tls:/etc/serveur-tls:ro" \
    --entrypoint sh "$image" /etc/serveur-tls/entree.sh >/dev/null
}
lancer
# Client : curl et openssl de la même image, sur le même réseau interne.
client() { docker run --rm --network "$id" --entrypoint "$1" "$image" "${@:2}"; }
certificat() {
  client sh -c "openssl s_client -connect serveur-tls:$1 -servername serveur-tls </dev/null 2>/dev/null \
    | openssl x509 -noout -subject -issuer -ext subjectAltName -fingerprint -sha256 2>/dev/null" || true
}
attendre 30 client curl -kfsS -o /dev/null -m 3 https://serveur-tls/_sante || echec "serveur TLS muet (docker logs $id)"

attendu "HTTPS : 200" "$(client curl -ksS -o /dev/null -w '%{http_code}' -m 5 https://serveur-tls/)" 200
if client curl -sS -o /dev/null -m 5 https://serveur-tls/ 2>/dev/null; then
  erreur "HTTPS sans -k accepté : le certificat devrait être inconnu du client"; fautes=$((fautes + 1))
else ok "HTTPS sans -k : certificat refusé par le client (autosigné, non approuvé)"; fi

c443="$(certificat 443)"; c636="$(certificat 636)"
grep -q 'subject=CN *= *serveur-tls' <<<"$c443" && ok "443 : sujet CN=serveur-tls" \
  || { erreur "443 : sujet inattendu : $(grep subject <<<"$c443")"; fautes=$((fautes + 1)); }
grep -q 'DNS:serveur-tls' <<<"$c443" && ok "443 : nom alternatif DNS:serveur-tls" \
  || { erreur "443 : nom alternatif absent"; fautes=$((fautes + 1)); }
attendu "autosigné (émetteur = sujet)" "$(sed -n 's/^issuer=//p' <<<"$c443")" "$(sed -n 's/^subject=//p' <<<"$c443")"
e443="$(sed -n 's/^sha256 Fingerprint=//Ip' <<<"$c443")"; e636="$(sed -n 's/^sha256 Fingerprint=//Ip' <<<"$c636")"
[[ -n "$e443" ]] || { erreur "443 : aucun certificat lu"; fautes=$((fautes + 1)); }
[[ -n "$e636" ]] || { erreur "636 : aucun certificat lu (LDAPS ne répond pas)"; fautes=$((fautes + 1)); }
attendu "636 (LDAPS) : même certificat que 443" "$e636" "$e443"

# LDAPS de bout en bout : ldapsearch (image de l'annuaire) sur ldaps://serveur-tls, sans port (636).
attendre 60 docker exec "$id-ldap" ldapsearch -x -H ldap://127.0.0.1:389 -b '' -s base namingContexts \
  || echec "annuaire d'essai muet"
racine="$(docker exec -e LDAPTLS_REQCERT=never "$id-ldap" ldapsearch -x -LLL -H ldaps://serveur-tls -b '' -s base \
  namingContexts 2>&1 | sed -n 's/^namingContexts: //p' || true)"
attendu "LDAPS (ldaps://serveur-tls, port 636) : namingContexts de l'annuaire" "$racine" "dc=example,dc=org"

for cible in https://1.1.1.1/ http://example.com/; do
  if docker exec "$id" curl -sS -o /dev/null -m 4 "$cible" >/dev/null 2>&1; then
    erreur "connexion vers $cible depuis le serveur TLS RÉUSSIE (doit échouer)"; fautes=$((fautes + 1))
  else ok "aucune sortie : $cible injoignable depuis le serveur TLS"; fi
done

# Certificat généré à chaque démarrage, jamais dans le dépôt.
docker rm -f "$id" >/dev/null; lancer
attendre 30 client curl -kfsS -o /dev/null -m 3 https://serveur-tls/_sante || echec "serveur TLS muet après relance"
nouveau="$(certificat 443 | sed -n 's/^sha256 Fingerprint=//Ip')"
if [[ -n "$nouveau" && "$nouveau" != "$e443" ]]; then ok "relance : nouveau certificat généré"
else erreur "relance : même certificat ou aucun ($nouveau)"; fautes=$((fautes + 1)); fi
if git -C "$d" ls-files serveur-tls | grep -qvE '^serveur-tls/(entree\.sh|nginx\.conf)$'; then
  erreur "serveur-tls/ suit d'autres fichiers que entree.sh et nginx.conf (certificat ou clé ?)"; fautes=$((fautes + 1))
else ok "dépôt : ni certificat ni clé suivis dans serveur-tls/"; fi

"$d/outils/isolement.sh" >/dev/null 2>&1 && ok "isolement statique : serveur-tls sur « interne » seul, sans port publié" \
  || { erreur "isolement statique refusé"; fautes=$((fautes + 1)); }

((fautes == 0)) || echec "$fautes contrôle(s) du serveur TLS d'essai en défaut"
ok "serveur TLS d'essai : HTTPS et LDAPS, certificat d'essai, aucune sortie"
