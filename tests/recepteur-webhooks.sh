#!/usr/bin/env bash
# Test : le récepteur de webhooks (D-027, recepteur-webhooks/recepteur.py) enregistre les appels et les rend lisibles, sans
# jamais rien envoyer. Lancé seul sur un réseau Docker interne (aucune route vers l'extérieur), avec l'image de la pile :
#   - un POST JSON est enregistré (méthode, chemin, en-têtes, corps, json) et reçoit 200 ;
#   - /echec/503/… est enregistré et reçoit 503 (essai d'un envoi refusé) ;
#   - GET /_appels?chemin=… filtre ; DELETE /_appels vide le journal ;
#   - utilisé comme mandataire (requête vers http://example.com/), il ne relaie rien : l'appel est enregistré chez lui.
# Tout ce qui est lancé est supprimé en sortant.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
id="essai-recepteur-$$"
image="$(sed -n 's/^ *image: \${HANGAR_PYTHON_IMAGE:-\(.*\)}$/\1/p' "$d/docker-compose.yml")"
[[ -n "$image" ]] || echec "image du récepteur introuvable dans docker-compose.yml"
nettoyer() {
  docker rm -f "$id" "$id-c" >/dev/null 2>&1 || true
  docker network rm "$id" >/dev/null 2>&1 || true
}
trap nettoyer EXIT
docker network create --internal "$id" >/dev/null
docker run -d --name "$id" --network "$id" --network-alias recepteur-webhooks --read-only \
  -v "$d/recepteur-webhooks:/recepteur:ro" "$image" python -I /recepteur/recepteur.py 8080 >/dev/null
# Client : curl de l'image du répartiteur, sur le même réseau interne.
client() { docker run --rm --network "$id" --entrypoint curl "$IMG_NGINX" -sS -m 5 "$@"; }
for _ in $(seq 1 30); do
  client -fs -o /dev/null http://recepteur-webhooks:8080/_sante 2>/dev/null && break
  sleep 1
done
client -fs -o /dev/null http://recepteur-webhooks:8080/_sante || echec "récepteur muet"
fautes=0
attendu() { if [[ "$2" == "$3" ]]; then ok "$1"; else erreur "$1 : obtenu « $2 », attendu « $3 »"; fautes=$((fautes + 1)); fi; }

code="$(client -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -H 'X-Hangar-Essai: un' \
  --data '{"action":"CREATED","nom":"essai"}' http://recepteur-webhooks:8080/audit/essai)"
attendu "POST enregistré" "$code" 200
code="$(client -o /dev/null -w '%{http_code}' -X POST --data 'texte' http://recepteur-webhooks:8080/echec/503/taches)"
attendu "/echec/503 : refus simulé" "$code" 503
code="$(client -o /dev/null -w '%{http_code}' -x http://recepteur-webhooks:8080 http://example.com/)"
attendu "pas un mandataire : répond lui-même" "$code" 200

journal="$(client http://recepteur-webhooks:8080/_appels)"
lire() { python3 -I -c "import json,sys; a=json.load(sys.stdin); print($1)" <<<"$journal" 2>/dev/null || echo "(illisible)"; }
attendu "journal : 3 appels" "$(lire 'len(a)')" 3
attendu "journal : méthode, chemin, json" "$(lire '(a[0]["methode"], a[0]["chemin"], a[0]["json"]["action"])')" "('POST', '/audit/essai', 'CREATED')"
attendu "journal : en-tête gardé" "$(lire 'a[0]["entetes"].get("X-Hangar-Essai")')" "un"
attendu "journal : corps texte" "$(lire '(a[1]["corps"], a[1]["json"])')" "('texte', None)"
journal="$(client 'http://recepteur-webhooks:8080/_appels?chemin=/audit')"
attendu "filtre sur le chemin" "$(lire '[x["chemin"] for x in a]')" "['/audit/essai']"
code="$(client -o /dev/null -w '%{http_code}' -X DELETE http://recepteur-webhooks:8080/_appels)"
attendu "DELETE /_appels" "$code" 204
journal="$(client http://recepteur-webhooks:8080/_appels)"
attendu "journal vidé" "$(lire 'len(a)')" 0

((fautes == 0)) || echec "$fautes contrôle(s) du récepteur de webhooks en défaut"
ok "récepteur de webhooks : enregistre, filtre, vide, ne relaie rien"
