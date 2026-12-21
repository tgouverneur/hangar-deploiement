#!/usr/bin/env bash
# HTTPS au répartiteur (RG-SOCLE-057 à RG-SOCLE-059, Q-SOCLE-005) : inactif par défaut, comme dans l'origine.
#
#   outils/https.sh activer [--fips] [--certificat <pem> --cle <pem>] [--nom <hôte>]
#   outils/https.sh desactiver
#   outils/https.sh etat
#
# activer : écrit repartiteur/https/ (ignoré par git : la clé n'est jamais commitée) : le certificat et sa clé (ceux
# donnés, sinon un certificat autosigné pour --nom, défaut localhost, valable 365 jours, pour l'essai local seulement),
# et ecoute.conf, inclus par le serveur principal de repartiteur/nginx.conf : écoute 8443 (publiée sur HANGAR_PORT_HTTPS),
# TLS 1.2 et 1.3 ; HSTS 7 776 000 s sans sous-domaines (nginx.conf). --fips : variante de RG-SOCLE-058, TLS 1.2 seul, suites
# ECDHE-RSA-AES256-GCM-SHA384 et ECDHE-RSA-AES128-GCM-SHA256 (le module FIPS de la bibliothèque TLS relève de l'image
# du répartiteur, pas de ce réglage). La configuration est contrôlée (nginx -t) avant d'être gardée, puis le répartiteur
# de la pile, s'il tourne, est rechargé (aucune instance arrêtée).
# desactiver : retire repartiteur/https/ et recharge. etat : dit si HTTPS est actif et pour quel nom.
# Code 0 : fait ; 1 : refus nommé (rien n'est changé).
. "$(dirname "$0")/lib.sh"

action="${1:-}"; shift || true
FIPS=0; CERT=""; CLE=""; NOM="localhost"
while (($#)); do
  case "$1" in
    --fips) FIPS=1 ;;
    --certificat) CERT="$2"; shift ;;
    --cle) CLE="$2"; shift ;;
    --nom) NOM="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
dossier="$DEPLOIEMENT/repartiteur/https"
[[ "$NOM" =~ ^[A-Za-z0-9.-]+$ ]] || echec "--nom : un nom d'hôte (lettres, chiffres, points, tirets)"

# Contrôle la configuration du répartiteur telle qu'elle serait chargée (instances résolues vers une adresse muette).
controle() {
  docker run --rm --entrypoint nginx -v "$1:/etc/nginx/repartiteur:ro" \
    --add-host backend-1:192.0.2.1 --add-host backend-2:192.0.2.1 --add-host frontend-1:192.0.2.1 --add-host frontend-2:192.0.2.1 \
    "$IMG_NGINX" -t -q -c /etc/nginx/repartiteur/nginx.conf
}
recharger() {
  if compose ps --status running --services 2>/dev/null | grep -qx repartiteur; then
    compose exec -T repartiteur nginx -c /etc/nginx/repartiteur/nginx.conf -s reload >/dev/null || echec "rechargement du répartiteur en échec"
    info "répartiteur de la pile $(projet) rechargé"
  fi
}

case "$action" in
  activer)
    if [[ -n "$CERT$CLE" ]]; then
      [[ -f "$CERT" && -f "$CLE" ]] || echec "--certificat et --cle : deux fichiers PEM lisibles"
    fi
    essai="$(mktemp -d)"; trap 'rm -rf "$essai"' EXIT
    cp "$DEPLOIEMENT/repartiteur/nginx.conf" "$essai/"
    mkdir -p "$essai/https"
    if [[ -n "$CERT" ]]; then
      cp "$CERT" "$essai/https/certificat.pem"; cp "$CLE" "$essai/https/cle.pem"
    else
      docker run --rm -u "$(id -u):$(id -g)" -v "$essai/https:/c" "$IMG_NGINX" openssl req -x509 -newkey rsa:2048 -nodes \
        -keyout /c/cle.pem -out /c/certificat.pem -days 365 -subj "/CN=$NOM" \
        -addext "subjectAltName=DNS:$NOM,DNS:localhost,IP:127.0.0.1" >/dev/null 2>&1 || echec "certificat autosigné impossible"
      info "certificat autosigné pour $NOM (essai local seulement)"
    fi
    chmod 600 "$essai/https/cle.pem"
    {
      echo "# Écrit par outils/https.sh ($( ((FIPS)) && echo "variante FIPS, RG-SOCLE-058" || echo "RG-SOCLE-057" ), nom $NOM). Ne pas éditer."
      echo "listen 8443 ssl;"
      echo "ssl_certificate /etc/nginx/repartiteur/https/certificat.pem;"
      echo "ssl_certificate_key /etc/nginx/repartiteur/https/cle.pem;"
      echo "ssl_session_timeout 30s;"
      if ((FIPS)); then
        echo "ssl_protocols TLSv1.2;"
        echo "ssl_ciphers ECDHE-RSA-AES256-GCM-SHA384:ECDHE-RSA-AES128-GCM-SHA256;"
        echo "ssl_prefer_server_ciphers on;"
      else
        echo "ssl_protocols TLSv1.2 TLSv1.3;"
      fi
    } > "$essai/https/ecoute.conf"
    controle "$essai" || echec "configuration HTTPS refusée par nginx -t : rien n'est changé"
    rm -rf "$dossier"; mkdir -p "$dossier"
    cp -p "$essai/https/"* "$dossier/"
    ok "HTTPS actif au répartiteur ($( ((FIPS)) && echo "FIPS : TLS 1.2, 2 suites" || echo "TLS 1.2 et 1.3" )) : https://$NOM:$(valeur_env HANGAR_PORT_HTTPS 8443)/"
    recharger
    ;;
  desactiver)
    rm -rf "$dossier"
    ok "HTTPS inactif au répartiteur"
    recharger
    ;;
  etat)
    if [[ -f "$dossier/ecoute.conf" ]]; then ok "HTTPS actif ($(head -1 "$dossier/ecoute.conf" | sed -E 's/^# Écrit par outils\/https.sh \((.*)\)\. .*/\1/'))"
    else info "HTTPS inactif"; fi
    ;;
  *) echec "usage : https.sh activer [--fips] [--certificat f --cle f] [--nom hôte] | desactiver | etat" ;;
esac
