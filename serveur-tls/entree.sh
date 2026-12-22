#!/bin/sh
# Serveur TLS d'essai (Q-COQUILLE-009) : à chaque démarrage, deux clés et deux certificats autosignés sont générés pour
# l'essai (nom commun et nom alternatif « serveur-tls », organisation « Hangar essai », 30 jours), en mémoire (/run, tmpfs),
# jamais écrits dans le dépôt : unité « HTTPS » pour le port 443, unité « LDAPS » pour le port 636 ; deux certificats
# distincts disent quel port a été lu (RG-COQUILLE-086 : ldaps:// sans port lit 636). Puis nginx répond en HTTPS (443) et
# en LDAPS (636, TLS terminé ici, relayé à l'annuaire d'essai openldap:389).
set -eu
d=/run/serveur-tls
mkdir -p "$d"
umask 077
for u in https ldaps; do
  U="$(echo "$u" | tr '[:lower:]' '[:upper:]')"
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout "$d/cle-$u.pem" -out "$d/certificat-$u.pem" \
    -subj "/CN=serveur-tls/O=Hangar essai/OU=$U" -addext "subjectAltName=DNS:serveur-tls" 2>/dev/null
  chmod 0644 "$d/certificat-$u.pem"
  openssl x509 -in "$d/certificat-$u.pem" -noout -subject -fingerprint -sha256 -enddate
done
exec nginx -c /etc/serveur-tls/nginx.conf -g 'daemon off;'
