#!/usr/bin/env bash
# Essai du délai de santé de l'installeur VM (essai X-013 : une petite machine lente a mis 1 119 s à démarrer le serveur) :
# une machine bridée (un quart de processeur) et un délai plus court que le démarrage réel (--timeout 60) fait finir l'installation par le code 5, « installé, démarre
# encore », avec les commandes status et token ; Hangar continue de démarrer seul, status passe à « Health: OK », et
# install.sh token rend le jeton. Machine Debian 13 vierge (tests/vm/conteneur.sh), supprimée en sortant. Pile d'essai :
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
dans mkdir -p /usr/local/share/ca-certificates /etc/docker/certs.d/10.0.2.2:5000
docker cp "$SORTIE/tls/ca.pem" "$NOM:/usr/local/share/ca-certificates/hangar-essai.crt" >/dev/null
docker cp "$SORTIE/tls/ca.pem" "$NOM:/etc/docker/certs.d/10.0.2.2:5000/ca.crt" >/dev/null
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
sain() { dans bash /opt/hangar/bin/install.sh status >/dev/null 2>&1; }
debut=$(date +%s)
attendre 1800 sain
controle "Hangar devient sain seul ($(( $(date +%s) - debut )) s après la fin de l'installeur) : status « Health: OK »" sain
code=0; dans bash /opt/hangar/bin/install.sh token > "$travail/token.txt" 2>&1 || code=$?
controle "install.sh token : « Open: https://$HOTE/ » et un jeton (non affiché), code $code" \
  bash -c "[ $code -eq 0 ] && grep -qxF 'Open: https://$HOTE/' '$travail/token.txt' && grep -qE '^Setup token: [A-Za-z0-9_-]{43} \(single use\)$' '$travail/token.txt'"
exit "$r"
