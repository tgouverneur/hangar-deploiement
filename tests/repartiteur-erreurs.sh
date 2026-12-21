#!/usr/bin/env bash
# Test (RG-SOCLE-131) : une erreur que le répartiteur rend lui-même porte le seul libellé standard du statut, sans
# « nginx » ni version dans la page, avec Cache-Control: must-revalidate,no-cache,no-store. Le vrai repartiteur/nginx.conf,
# instances absentes (leurs noms pointent vers une adresse de documentation, RFC 5737, injoignable du réseau interne) : requête mal encodée (400), ligne de requête illisible
# (400), en-tête trop long (400, code interne 494), adresse trop longue (414), aucune instance joignable (502).
# Tout ce qui est lancé est supprimé en sortant.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
id="essai-repartiteur-erreurs-$$"
nettoyer() { docker rm -f "$id" >/dev/null 2>&1 || true; docker network rm "$id" >/dev/null 2>&1 || true; }
trap nettoyer EXIT
docker network create --internal "$id" >/dev/null
docker run -d --name "$id" --network "$id" --network-alias repartiteur \
  --add-host backend-1:192.0.2.1 --add-host backend-2:192.0.2.1 --add-host frontend-1:192.0.2.1 --add-host frontend-2:192.0.2.1 \
  -v "$d/repartiteur/nginx.conf:/etc/nginx/nginx.conf:ro" "$IMG_NGINX" >/dev/null
# Requêtes brutes (printf | nc) depuis un conteneur du même réseau : curl corrigerait l'adresse mal encodée.
# L'entrée reste ouverte 4 s : nc fermerait sinon la connexion avant la réponse (nginx : 499).
brut() { docker run --rm -i --network "$id" "$IMG_ALPINE" sh -c '{ cat; sleep 4; } | nc -w 6 repartiteur 8080'; }
for _ in $(seq 1 30); do
  printf 'GET /repartiteur/sante HTTP/1.0\r\n\r\n' | brut 2>/dev/null | grep -q ' 200 ' && break
  sleep 1
done
fautes=0
controler() {
  local nom="$1" attendu="$2" reponse
  reponse="$(brut)"
  local statut; statut="$(head -1 <<<"$reponse" | tr -d '\r' | cut -d' ' -f2)"
  local corps; corps="$(sed '1,/^\r\{0,1\}$/d' <<<"$reponse")"
  if [[ "$statut" != "$attendu" ]]; then erreur "$nom : statut « $statut », attendu $attendu"; fautes=$((fautes + 1)); return; fi
  if grep -qi 'nginx' <<<"$corps"; then erreur "$nom : la page porte « nginx »"; fautes=$((fautes + 1)); return; fi
  if grep -qE '[0-9]+\.[0-9]+\.[0-9]+' <<<"$corps"; then erreur "$nom : la page porte un numéro de version"; fautes=$((fautes + 1)); return; fi
  if ! grep -q "<title>$attendu " <<<"$corps"; then erreur "$nom : libellé du statut absent de la page"; fautes=$((fautes + 1)); return; fi
  if ! grep -qi '^Cache-Control: must-revalidate,no-cache,no-store' <<<"$reponse"; then
    erreur "$nom : en-tête Cache-Control absent"; fautes=$((fautes + 1)); return
  fi
  ok "$nom : $statut, $(grep -o '<title>[^<]*' <<<"$corps" | cut -c8-), sans nom de serveur, sans cache"
}
controler "adresse mal encodée" 400 < <(printf 'GET /api/v1/%%zz HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n')
controler "ligne de requête illisible" 400 < <(printf 'BONJOUR\r\n\r\n')
controler "en-tête trop long" 400 < <({ printf 'GET / HTTP/1.1\r\nHost: localhost\r\nX-Long: '; head -c 40000 /dev/zero | tr '\0' a; printf '\r\nConnection: close\r\n\r\n'; })
controler "adresse trop longue" 414 < <({ printf 'GET /'; head -c 20000 /dev/zero | tr '\0' a; printf ' HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n'; })
controler "aucune instance joignable" 502 < <(printf 'GET /api/v1/session HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n')
((fautes == 0)) || echec "$fautes erreur(s) du répartiteur non conformes à RG-SOCLE-131"
ok "erreurs rendues par le répartiteur : libellé du statut seul, sans nom ni version du serveur (RG-SOCLE-131)"
