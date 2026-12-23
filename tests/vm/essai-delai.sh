#!/usr/bin/env bash
# Essai du délai de santé de l'installeur VM (essai X-013 : une petite machine lente a mis 1 119 s à démarrer le serveur) :
# une machine bridée (un quart de processeur) et un délai plus court que le démarrage réel (--timeout 60) fait finir l'installation par le code 5, « installé, démarre
# encore », avec les commandes status et token ; Hangar continue de démarrer seul, status passe à « Health: OK », et
# install.sh token rend le jeton ; hangar.service reste actif (jamais en échec) et status est cohérent ; l'autorité
# d'essai suffit dans la confiance du système (essai négatif : retirée, Docker relancé, le tirage échoue). Machine Debian 13 vierge (tests/vm/conteneur.sh), supprimée en sortant. Pile d'essai :
#
#   outils/verrou.sh executer pile-1 --attente 3600 -- tests/vm/essai-delai.sh <N> [--sortie d]
#
# Prérequis : N publiée par outils/publication-locale.sh, registre et site servis (publication-locale.sh servir).
# Le jeton n'est jamais affiché. Code 0 : tout est vert ; 1 : un contrôle en défaut (nommé).
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
. "$ICI/../../outils/lib.sh"

N="${1:-}"; shift || true
SORTIE="$HANGAR_RACINE/.publication"
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ "$N" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || echec "usage : essai-delai.sh <N> [--sortie d]"
MACHINE="$ICI/conteneur.sh"; NOM=hangar-essai-machine; HOTE=hangar.example.org; SITE="https://10.0.2.2:5443"
travail="$(mktemp -d)"; chmod 700 "$travail"
r=0
nettoyer() { "$MACHINE" arreter >/dev/null 2>&1 || true; rm -rf "$travail"; info "machine d'essai supprimée"; }
trap nettoyer EXIT
controle() { local d="$1"; shift; if "$@"; then ok "$d"; else erreur "$d"; r=1; fi; }
dans() { docker exec -i "$NOM" "$@"; }

"$MACHINE" demarrer || echec "machine d'essai"
# Autorité d'essai : confiance du système seulement, pas de /etc/docker/certs.d. Docker, posé ensuite par l'installeur,
# lit la confiance du système à son démarrage (ce que dit le guide pour assistants ; vérifié en fin d'essai).
dans mkdir -p /usr/local/share/ca-certificates
docker cp "$SORTIE/tls/ca.pem" "$NOM:/usr/local/share/ca-certificates/hangar-essai.crt" >/dev/null
dans update-ca-certificates >/dev/null 2>&1
dans curl -fsS -o /root/install.sh "$SITE/releases/$N/install.sh" || echec "installeur de $N introuvable sur le site de l'essai"

# Petite machine lente : le conteneur est bridé à un quart de processeur pendant l'installation (le serveur démarre alors
# en bien plus de 60 s), puis rendu à tout le poste.
docker update --cpus 0.25 "$NOM" >/dev/null || echec "bridage du processeur de la machine d'essai"
code=0
dans bash /root/install.sh install --hostname "$HOTE" --version "$N" --versions-url "$SITE/releases/versions.json" \
  --timeout 60 --yes > "$travail/install.txt" 2>&1 || code=$?
controle "délai de 60 s dépassé : code $code (5 attendu)" test "$code" -eq 5
controle "message : « Hangar $N is installed but was not healthy after 60 s; it keeps starting in the background. »" \
  grep -qF "Hangar $N is installed but was not healthy after 60 s; it keeps starting in the background." "$travail/install.txt"
controle "message : commandes status et token, journaux" \
  bash -c "grep -qF 'sudo /opt/hangar/bin/install.sh status' '$travail/install.txt' && grep -qF 'sudo /opt/hangar/bin/install.sh token' '$travail/install.txt' && grep -qF 'Installer log: /var/log/hangar/installer.log' '$travail/install.txt'"
docker update --cpus "$(nproc)" "$NOM" >/dev/null || true
controle "pas de « Failed » ni de « Nothing was installed »" bash -c "! grep -qE 'Failed|Nothing was installed' '$travail/install.txt'"
controle "start_period du serveur au délai (60 s)" dans grep -q 'start_period: 60s' "/opt/hangar/versions/$N/compose.yml"
controle "images tirées sans /etc/docker/certs.d (autorité dans la confiance du système, Docker posé après)" \
  bash -c "! docker exec $NOM test -e /etc/docker/certs.d"
# Le service systemd ne bloque pas sur la santé : il est actif dès que les conteneurs sont lancés, jamais en échec.
attendre 120 dans bash -c '[ "$(systemctl is-active hangar.service)" = active ]'
controle "hangar.service actif pendant que Hangar démarre (pas en échec)" dans bash -c '[ "$(systemctl is-active hangar.service)" = active ]'
dans bash /opt/hangar/bin/install.sh status > "$travail/status-1.txt" 2>&1 || true
controle "status pendant le démarrage : « Health: STARTING » ou « Health: OK », jamais « Service: failed » ($(grep -o 'Health: [A-Z ]*' "$travail/status-1.txt" | head -1))" \
  bash -c "grep -qE '^Health: (STARTING|OK)' '$travail/status-1.txt' && ! grep -q 'Service: failed' '$travail/status-1.txt'"
sain() { dans bash /opt/hangar/bin/install.sh status >/dev/null 2>&1; }
debut=$(date +%s)
attendre 1800 sain
controle "Hangar devient sain seul ($(( $(date +%s) - debut )) s après la fin de l'installeur) : status « Health: OK »" sain
dans bash /opt/hangar/bin/install.sh status > "$travail/status-2.txt" 2>&1 || true
controle "status une fois sain : « Service: active, enabled at boot » et « Health: OK »" \
  bash -c "grep -qxF 'Service: active, enabled at boot' '$travail/status-2.txt' && grep -qx 'Health: OK' '$travail/status-2.txt'"
code=0; dans bash /opt/hangar/bin/install.sh token > "$travail/token.txt" 2>&1 || code=$?
controle "install.sh token : « Open: https://$HOTE/ » et un jeton (non affiché), code $code" \
  bash -c "[ $code -eq 0 ] && grep -qxF 'Open: https://$HOTE/' '$travail/token.txt' && grep -qE '^Setup token: [A-Za-z0-9_-]{43} \(single use\)$' '$travail/token.txt'"
# Essai négatif de l'autorité : retirée de la confiance du système et Docker relancé, la même image n'est plus tirée
# (erreur de certificat) ; Docker ne lit donc la confiance du système qu'à son démarrage.
# Par son étiquette (toujours demandée au registre), lue dans images.json de la publication d'essai.
image="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["proxy"]["reference"])' "$SORTIE/$N/images.json")"
controle "image du proxy tirée de nouveau ($image)" dans docker pull -q "$image"
dans rm -f /usr/local/share/ca-certificates/hangar-essai.crt
dans update-ca-certificates --fresh >/dev/null 2>&1
dans systemctl restart docker
code=0; dans docker pull -q "$image" > "$travail/pull.txt" 2>&1 || code=$?
controle "sans l'autorité dans le système, Docker relancé : tirage refusé (certificat), code $code" \
  bash -c "[ $code -ne 0 ] && grep -qiE 'x509|certificate' '$travail/pull.txt'"
exit "$r"
