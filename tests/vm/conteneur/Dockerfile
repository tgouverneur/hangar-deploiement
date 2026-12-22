# Machine d'essai de repli de l'installeur VM (X-012) : Debian 13 avec systemd, dans un conteneur privilégié, quand la VM
# qemu n'est pas praticable (poste sans KVM). Vierge comme une image cloud : ni Docker, ni Hangar ; seulement ce qu'une
# image cloud Debian porte déjà (systemd, curl, python3, openssl, ss, sudo) et iptables (redirection de l'essai vers le
# registre et le site locaux : tests/vm/conteneur.sh).
FROM debian:trixie-20261123
ENV container=docker
RUN apt-get update -q && DEBIAN_FRONTEND=noninteractive apt-get install -q -y --no-install-recommends \
      systemd systemd-sysv dbus curl ca-certificates python3 openssl iproute2 procps sudo iptables kmod \
 && rm -rf /var/lib/apt/lists/* \
 && systemctl mask getty.target systemd-firstboot.service systemd-udevd.service systemd-modules-load.service \
 && echo hangar.example.org > /etc/hostname
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
