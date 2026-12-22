#!/bin/sh
# Serveur TLS d'essai (Q-COQUILLE-009) : à chaque démarrage, une clé et un certificat autosigné sont générés pour l'essai
# (nom commun et nom alternatif « serveur-tls », 30 jours), en mémoire (/run, tmpfs), jamais écrits dans le dépôt ; puis
# nginx répond en HTTPS (443) et en LDAPS (636, TLS terminé ici, relayé à l'annuaire d'essai openldap:389).
set -eu
d=/run/serveur-tls
mkdir -p "$d"
umask 077
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout "$d/cle.pem" -out "$d/certificat.pem" \
  -subj "/CN=serveur-tls/O=Hangar essai/OU=Pile d essai" -addext "subjectAltName=DNS:serveur-tls" 2>/dev/null
chmod 0644 "$d/certificat.pem"
openssl x509 -in "$d/certificat.pem" -noout -subject -fingerprint -sha256 -enddate
exec nginx -c /etc/serveur-tls/nginx.conf -g 'daemon off;'
