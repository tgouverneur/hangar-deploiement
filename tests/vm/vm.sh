#!/usr/bin/env bash
# VM d'essai de l'installeur (X-012, spec INSTALLATION § 7) : une VM Debian 13 vierge, image cloud officielle, sous qemu.
#
#   tests/vm/vm.sh demarrer [--memoire Mo] [--cpus n]   crée un disque neuf (calque sur l'image de base) et démarre la VM
#   tests/vm/vm.sh ssh [commande…]                       commande en root dans la VM (sans commande : shell)
#   tests/vm/vm.sh copier <fichier local> <chemin VM>    dépose un fichier dans la VM
#   tests/vm/vm.sh redemarrer                            redémarre la VM (le disque est gardé) et attend SSH
#   tests/vm/vm.sh relancer [--memoire Mo] [--cpus n]    relance qemu sur le disque existant (VM arrêtée net, par exemple
#                                                        processus qemu tué) et attend SSH
#   tests/vm/vm.sh arreter                               arrête la VM et supprime son disque et sa clé
#   tests/vm/vm.sh etat
#
# À lancer sous [verrou] pile-1 ou pile-2 (D-024) : une VM d'essai compte comme une pile.
# Image : Debian 13 « genericcloud » amd64, téléchargée une fois dans <racine>/.outils/telechargements, empreinte SHA-512
# vérifiée (debian13.sha512, tirée de SHA512SUMS de cloud.debian.org). Version figée ci-dessous.
# Accélération KVM si /dev/kvm est lisible par l'utilisateur, sinon émulation (TCG, plusieurs fils).
# Réseau qemu « user » : la VM sort vers Internet par l'hôte (dépôt de paquets de Docker, Q-INSTALLATION-004) et joint
# l'hôte à 10.0.2.2 (= 127.0.0.1 de l'hôte : registre et fichier des versions de l'essai local du pipeline).
# Ports de l'hôte, liés à 127.0.0.1 : SSH VM_PORT_SSH (2222), HTTPS VM_PORT_HTTPS (2443 → 443), HTTP VM_PORT_HTTP (2080 → 80),
# docker VM_PORT_DOCKER (2800 → 18000, 2801 → 18001).
# Aucun secret : la clé SSH est tirée pour chaque VM et supprimée avec elle.
set -euo pipefail

ICI="$(cd "$(dirname "$0")" && pwd)"
DEPLOIEMENT="$(cd "$ICI/../.." && pwd)"
. "$DEPLOIEMENT/outils/lib.sh"

IMAGE_NOM="debian-13-genericcloud-amd64-20261217-2695.qcow2"
IMAGE_URL="https://cloud.debian.org/images/cloud/trixie/20261217-2695/$IMAGE_NOM"
TELE="$HANGAR_RACINE/.outils/telechargements"
ETAT="$HANGAR_RACINE/.outils/vm-essai"
PORT_SSH="${VM_PORT_SSH:-2222}"
PORT_HTTPS="${VM_PORT_HTTPS:-2443}"
PORT_HTTP="${VM_PORT_HTTP:-2080}"
PORT_DOCKER="${VM_PORT_DOCKER:-2800}"

cle="$ETAT/cle"
ssh_vm() {
  ssh -q -i "$cle" -p "$PORT_SSH" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 \
      -o ServerAliveInterval=15 -o LogLevel=ERROR debian@127.0.0.1 "$@"
}

attendre_ssh() {
  local limite=$(( $(date +%s) + ${1:-900} ))
  while ! ssh_vm true 2>/dev/null; do
    (( $(date +%s) < limite )) || echec "la VM ne répond pas en SSH (journal : $ETAT/console.log)"
    sleep 5
  done
}

lancer_qemu() {
  local accel="tcg" cpu="max" fils=(-accel "tcg,thread=multi")
  if [[ -r /dev/kvm && -w /dev/kvm ]]; then accel="kvm"; cpu="host"; fils=(-accel kvm); fi
  printf '%s\n' "$accel" > "$ETAT/accel"
  qemu-system-x86_64 -name hangar-essai-vm -machine q35 "${fils[@]}" -cpu "$cpu" \
    -smp "$(cat "$ETAT/cpus")" -m "$(cat "$ETAT/memoire")" \
    -drive file="$ETAT/disque.qcow2",if=virtio,format=qcow2 \
    -drive file="$ETAT/seed.iso",if=virtio,format=raw,readonly=on \
    -netdev "user,id=n0,hostfwd=tcp:127.0.0.1:$PORT_SSH-:22,hostfwd=tcp:127.0.0.1:$PORT_HTTPS-:443,hostfwd=tcp:127.0.0.1:$PORT_HTTP-:80,hostfwd=tcp:127.0.0.1:$PORT_DOCKER-:18000,hostfwd=tcp:127.0.0.1:$((PORT_DOCKER + 1))-:18001" \
    -device virtio-net-pci,netdev=n0 \
    -display none -serial file:"$ETAT/console.log" -daemonize -pidfile "$ETAT/qemu.pid"
}

action="${1:-}"; shift || true
case "$action" in
  demarrer)
    MEM=4096; CPUS=2
    while (($#)); do case "$1" in --memoire) MEM="$2"; shift ;; --cpus) CPUS="$2"; shift ;; *) echec "option inconnue : $1" ;; esac; shift; done
    [[ -f "$ETAT/qemu.pid" ]] && kill -0 "$(cat "$ETAT/qemu.pid")" 2>/dev/null && echec "une VM d'essai tourne déjà (tests/vm/vm.sh arreter)"
    mkdir -p "$TELE" "$ETAT"; chmod 700 "$ETAT"
    if [[ ! -f "$TELE/$IMAGE_NOM" ]]; then
      info "téléchargement de $IMAGE_NOM"
      curl -fsSL -o "$TELE/$IMAGE_NOM.part" "$IMAGE_URL" && mv "$TELE/$IMAGE_NOM.part" "$TELE/$IMAGE_NOM"
    fi
    ( cd "$TELE" && sha512sum -c --quiet debian13.sha512 ) || echec "empreinte SHA-512 de $IMAGE_NOM fausse"
    rm -f "$ETAT/disque.qcow2" "$cle" "$cle.pub"
    qemu-img create -q -f qcow2 -F qcow2 -b "$TELE/$IMAGE_NOM" "$ETAT/disque.qcow2" 40G
    ssh-keygen -q -t ed25519 -N "" -C hangar-essai-vm -f "$cle"
    cat > "$ETAT/user-data" <<EOF
#cloud-config
hostname: hangar
fqdn: hangar.example.org
manage_etc_hosts: true
users:
  - name: debian
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    ssh_authorized_keys: ["$(cat "$cle.pub")"]
package_update: false
package_upgrade: false
EOF
    printf 'instance-id: hangar-essai-%s\nlocal-hostname: hangar\n' "$(date +%s)" > "$ETAT/meta-data"
    cloud-localds "$ETAT/seed.iso" "$ETAT/user-data" "$ETAT/meta-data"
    printf '%s\n' "$MEM" > "$ETAT/memoire"; printf '%s\n' "$CPUS" > "$ETAT/cpus"
    debut=$(date +%s)
    lancer_qemu
    info "VM lancée ($(cat "$ETAT/accel"), $CPUS CPU, $MEM Mo) : attente de SSH"
    attendre_ssh 1200
    ok "VM prête en $(( $(date +%s) - debut )) s (ssh : tests/vm/vm.sh ssh)"
    ;;
  ssh)
    # ssh rejoint ses arguments et les fait relire par le shell distant : la commande est citée deux fois.
    if (($#)); then cmd="$(printf '%q ' "$@")"; ssh_vm "sudo -n bash -c $(printf '%q' "$cmd")"; else ssh_vm -t sudo -i; fi
    ;;
  copier)
    [[ $# -eq 2 ]] || echec "usage : vm.sh copier <local> <chemin VM>"
    ssh_vm "sudo -n tee $(printf '%q' "$2") >/dev/null" < "$1"
    ;;
  relancer)
    [[ -f "$ETAT/disque.qcow2" ]] || echec "aucun disque de VM d'essai ($ETAT)"
    [[ -f "$ETAT/qemu.pid" ]] && kill -0 "$(cat "$ETAT/qemu.pid")" 2>/dev/null && echec "la VM d'essai tourne déjà"
    while (($#)); do case "$1" in --memoire) printf '%s\n' "$2" > "$ETAT/memoire"; shift ;; --cpus) printf '%s\n' "$2" > "$ETAT/cpus"; shift ;; *) echec "option inconnue : $1" ;; esac; shift; done
    lancer_qemu
    attendre_ssh 1200
    ok "VM relancée sur son disque"
    ;;
  redemarrer)
    ssh_vm sudo -n systemctl reboot || true
    sleep 15
    attendre_ssh 1200
    ok "VM redémarrée"
    ;;
  arreter)
    if [[ -f "$ETAT/qemu.pid" ]]; then
      pid="$(cat "$ETAT/qemu.pid")"
      kill "$pid" 2>/dev/null || true
      for _ in $(seq 1 20); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
      kill -9 "$pid" 2>/dev/null || true
    fi
    rm -rf "$ETAT"
    ok "VM d'essai arrêtée, disque et clé supprimés"
    ;;
  etat)
    if [[ -f "$ETAT/qemu.pid" ]] && kill -0 "$(cat "$ETAT/qemu.pid")" 2>/dev/null; then
      echo "en marche ($(cat "$ETAT/accel"), pid $(cat "$ETAT/qemu.pid"))"
    else
      echo "arrêtée"; exit 1
    fi
    ;;
  *) echec "usage : vm.sh demarrer|ssh|copier|redemarrer|arreter|etat" ;;
esac
