#!/bin/sh
# Aide « external_acl » de squid (RG-SOCLE-132, Q-SOCLE-003) : un hôte par ligne sur l'entrée, « OK » s'il est dans la
# liste des hôtes distants qu'un administrateur a permis (fichier réécrit par chaque instance de hangar-backend,
# HANGAR_PROXY_REMOTE_HOSTS_FILE), « ERR » sinon. Nom exact, casse ignorée ; pas les sous-domaines. Fichier absent ou
# illisible : « ERR » (rien de plus que sortie/autorises.txt ne sort).
f="${HANGAR_SORTIE_HOTES:-/var/lib/hangar-sortie/remote-hosts.txt}"
while read -r hote _; do
  h="$(printf '%s' "$hote" | tr '[:upper:]' '[:lower:]')"
  if [ -n "$h" ] && [ -r "$f" ] && grep -qxF -- "$h" "$f"; then
    echo OK
  else
    echo ERR
  fi
done
