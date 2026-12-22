#!/usr/bin/env bash
# [sante] Tous les services de la pile répondent.
#
#   outils/sante.sh [--attente <secondes>]      (défaut 60 : délai maximal pour que tout réponde)
#
# Pour chaque service déclaré dans docker-compose.yml : conteneur en marche, sain s'il a un contrôle de santé, et sonde
# réseau propre au service (HTTP ou TCP), lancée depuis un conteneur jetable sur le réseau interne de la pile ; puis le
# répartiteur, vu de l'hôte. Code 0 : tout répond ; 1 : la liste des services en défaut.
. "$(dirname "$0")/lib.sh"

ATTENTE=60
while (($#)); do
  case "$1" in
    --attente) ATTENTE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done

p="$(projet)"
reseau="${p}_interne"
docker network inspect "$reseau" >/dev/null 2>&1 || echec "pile $p non lancée (réseau $reseau absent)"
sante_serveur="$(valeur_env HANGAR_BACKEND_SANTE /actuator/health)"
port_http="$(valeur_env HANGAR_PORT_HTTP 8080)"

# Sonde de chaque service, exécutée dans le réseau interne (BusyBox : wget, nc).
sonde_de() {
  case "$1" in
    backend-*)  echo "wget -q -T 4 -O /dev/null http://$1:8080$sante_serveur" ;;
    frontend-*) echo "wget -q -T 4 -O /dev/null http://$1:80/" ;;
    repartiteur) echo "wget -q -T 4 -O /dev/null http://repartiteur:8080/repartiteur/sante" ;;
    postgres)   echo "nc -z -w 3 postgres 5432" ;;
    minio)      echo "wget -q -T 4 -O /dev/null http://minio:9000/minio/health/live" ;;
    openldap)   echo "nc -z -w 3 openldap 389" ;;
    mailpit)    echo "wget -q -T 4 -O /dev/null http://mailpit:8025/livez && nc -z -w 3 mailpit 1025" ;;
    keycloak)   echo "wget -q -T 4 -O /dev/null http://keycloak:9000/health/ready" ;;
    sortie)     echo "nc -z -w 3 sortie 3128" ;;
    recepteur-webhooks) echo "wget -q -T 4 -O /dev/null http://recepteur-webhooks:8080/_sante" ;;
    # Q-COQUILLE-009 : HTTPS et LDAPS (le certificat lui-même est contrôlé par le contrôle de santé du conteneur).
    serveur-tls) echo "nc -z -w 3 serveur-tls 443 && nc -z -w 3 serveur-tls 636" ;;
    *)          echo "" ;;
  esac
}

mapfile -t services < <(compose config --services)
# Un seul conteneur d'essai, qui sonde tout en boucle jusqu'au délai ; il imprime « nom OK » ou « nom KO ».
script='fin=$(( $(date +%s) + '"$ATTENTE"' )); '
for s in "${services[@]}"; do
  c="$(sonde_de "$s")"
  [[ -z "$c" ]] && { erreur "$s : aucune sonde définie (à ajouter à outils/sante.sh)"; script+="echo '$s KO'; "; continue; }
  script+="until $c >/dev/null 2>&1; do [ \$(date +%s) -ge \$fin ] && break; sleep 2; done; "
  script+="if $c >/dev/null 2>&1; then echo '$s OK'; else echo '$s KO'; fi; "
done

defauts=()
resultats="$(timeout $((ATTENTE + 60)) docker run --rm --network "$reseau" "$IMG_ALPINE" sh -c "$script" 2>/dev/null || true)"
# État des conteneurs lu APRÈS l'attente : un service qui démarrait (« starting ») a eu le délai pour devenir sain.
etats=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
  etats="$(compose ps -a --format '{{.Service}} {{.State}} {{.Health}}' 2>/dev/null || true)"
  grep -q ' starting$' <<<"$etats" || break
  sleep 2
done
for s in "${services[@]}"; do
  read -r _ etat sante < <(grep -E "^$s " <<<"$etats" || echo "$s absent")
  if [[ "$etat" != running ]]; then defauts+=("$s (conteneur : ${etat:-absent})"); continue; fi
  if [[ -n "${sante:-}" && "$sante" != healthy ]]; then defauts+=("$s (contrôle de santé : $sante)"); continue; fi
  grep -qx "$s OK" <<<"$resultats" || { defauts+=("$s (ne répond pas)"); continue; }
  ok "$s"
done

# Le répartiteur vu de l'hôte (ce que voit l'utilisateur).
if attendre 10 curl -fsS -o /dev/null "http://127.0.0.1:${port_http}/repartiteur/sante"; then
  ok "répartiteur sur 127.0.0.1:${port_http}"
else
  defauts+=("répartiteur (127.0.0.1:${port_http} ne répond pas)")
fi

if ((${#defauts[@]})); then
  for d in "${defauts[@]}"; do erreur "$d"; done
  echec "${#defauts[@]} service(s) en défaut dans la pile $p"
fi
ok "pile $p : ${#services[@]} services répondent"
