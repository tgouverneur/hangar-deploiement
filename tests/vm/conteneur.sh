#!/usr/bin/env bash
# Machine d'essai de repli de l'installeur VM (X-012) : Debian 13 avec systemd dans un conteneur privilégié, quand la VM qemu
# (tests/vm/vm.sh) n'est pas praticable : sans KVM, Hangar y démarre en plus de 20 min, et le poste partagé peut tuer qemu
# faute de mémoire. Même usage que vm.sh, à lancer sous [verrou] pile-1 ou pile-2 (D-024).
#
#   tests/vm/conteneur.sh demarrer      construit l'image (tests/vm/conteneur/Dockerfile) et démarre une machine vierge
#   tests/vm/conteneur.sh ssh [cmd…]    commande en root dans la machine (sans commande : shell)
#   tests/vm/conteneur.sh copier <local> <chemin>
#   tests/vm/conteneur.sh redemarrer    arrête et relance le conteneur (comme un redémarrage : /var/lib/docker gardé)
#   tests/vm/conteneur.sh arreter       supprime la machine, son Docker interne et le réseau d'essai
#
# Docker de la machine : son propre moteur (/var/lib/docker sur un volume, docker dans docker). Réseau : un réseau d'essai
# relie la machine au registre et au site de l'essai local (outils/publication-locale.sh) ; dans la machine, 10.0.2.2:5000
# et 10.0.2.2:5443 (les adresses que voit une VM qemu) sont redirigées vers eux, si bien que le même fichier des versions
# sert aux deux. Aucun port publié sur l'hôte.
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
. "$ICI/../../outils/lib.sh"
NOM=hangar-essai-machine
RESEAU=hangar-essai-machine
IMAGE=hangar-essai-machine:debian13

dans() { docker exec -i "$NOM" "$@"; }
redirections() {
  local reg site
  reg="$(docker inspect -f "{{(index .NetworkSettings.Networks \"$RESEAU\").IPAddress}}" hangar-publication-registre)"
  site="$(docker inspect -f "{{(index .NetworkSettings.Networks \"$RESEAU\").IPAddress}}" hangar-publication-site)"
  dans iptables -t nat -A OUTPUT -d 10.0.2.2 -p tcp --dport 5000 -j DNAT --to-destination "$reg:5000"
  dans iptables -t nat -A OUTPUT -d 10.0.2.2 -p tcp --dport 5443 -j DNAT --to-destination "$site:5443"
}

action="${1:-}"; shift || true
case "$action" in
  demarrer)
    docker inspect "$NOM" >/dev/null 2>&1 && echec "la machine d'essai existe déjà (tests/vm/conteneur.sh arreter)"
    for c in hangar-publication-registre hangar-publication-site; do
      [[ "$(docker inspect -f '{{.State.Running}}' "$c" 2>/dev/null)" == true ]] || echec "$c ne tourne pas (outils/publication-locale.sh servir)"
    done
    docker build -q -t "$IMAGE" "$ICI/conteneur" >/dev/null
    docker network create "$RESEAU" >/dev/null 2>&1 || true
    for c in hangar-publication-registre hangar-publication-site; do docker network connect "$RESEAU" "$c" 2>/dev/null || true; done
    docker run -d --name "$NOM" --hostname hangar.example.org --privileged --cgroupns=private \
      --tmpfs /run --tmpfs /run/lock -v "$NOM-docker:/var/lib/docker" -v "$NOM-containerd:/var/lib/containerd" --network "$RESEAU" "$IMAGE" >/dev/null
    attendre 60 docker exec "$NOM" systemctl is-system-running --wait || true
    redirections
    ok "machine d'essai prête (Debian 13, systemd $(dans systemctl --version | head -1 | cut -d' ' -f2))"
    ;;
  ssh)
    if (($#)); then dans bash -c "$(printf '%q ' "$@")"; else docker exec -it "$NOM" bash; fi
    ;;
  copier)
    [[ $# -eq 2 ]] || echec "usage : conteneur.sh copier <local> <chemin>"
    docker cp "$1" "$NOM:$2"
    ;;
  redemarrer)
    docker restart -t 120 "$NOM" >/dev/null
    attendre 60 docker exec "$NOM" systemctl is-system-running --wait || true
    redirections
    ok "machine d'essai redémarrée"
    ;;
  arreter)
    docker rm -f "$NOM" >/dev/null 2>&1 || true
    docker volume rm "$NOM-docker" "$NOM-containerd" >/dev/null 2>&1 || true
    for c in hangar-publication-registre hangar-publication-site; do docker network disconnect "$RESEAU" "$c" 2>/dev/null || true; done
    docker network rm "$RESEAU" >/dev/null 2>&1 || true
    ok "machine d'essai supprimée (conteneur, Docker interne, réseau)"
    ;;
  *) echec "usage : conteneur.sh demarrer|ssh|copier|redemarrer|arreter" ;;
esac
