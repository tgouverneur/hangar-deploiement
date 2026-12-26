#!/usr/bin/env bash
# Essai rapide, sans VM ni réseau, de l'installeur VM et du pipeline de publication (joué par outils/controler.sh deploiement).
# L'essai complet sur une VM Debian vierge est tests/vm/ (vm.sh, versions-essai.sh ; OUTILS.md, [installeur-vm]).
#   - shellcheck de vm/install.sh, publication/*.sh, tests/vm/*.sh (hors de la liste du contrôle ordinaire) ;
#   - install.sh : aide et code 2, refus sans root (RG-INSTALLATION-013), choix de version, minimumFrom et refus, déjà à jour
#     (RG-INSTALLATION-024, -025), image sans empreinte refusée (RG-INSTALLATION-031), demande de mise à jour falsifiée ;
#   - fichier-versions.sh : ajout, refus d'une version déjà présente, fichier mal formé refusé ;
#   - délai des mises à jour (--update-timeout, RG-INSTALLATION-042), renvois au guide de mise à jour (RG-INSTALLATION-041),
#     clé de chiffrement marquée « createdBy: installation » (RG-INSTALLATION-008) ;
#   - installeur.sh : marquage de la version, de l'adresse du site et somme ; garde de publication (D-034).
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
D="$(cd "$ICI/.." && pwd)"
. "$D/outils/lib.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
r=0
bon()  { ok "$1"; }
faux() { erreur "$1"; r=1; }
attendu() { # <libellé> <code attendu> <motif attendu dans la sortie> -- commande…
  local lib="$1" code="$2" motif="$3"; shift 4
  local out c=0
  out="$("$@" 2>&1)" || c=$?
  if [[ "$c" == "$code" ]] && grep -qE -- "$motif" <<<"$out"; then bon "$lib"; else faux "$lib (code $c, sortie : ${out:0:300})"; fi
}

# Les motifs se développent dans $D : lancé d'un autre dossier (controler.sh), ils restaient tels quels.
(cd "$D" && docker run --rm -v "$D:/d:ro" -w /d "$IMG_SHELLCHECK" -x -S warning vm/install.sh publication/*.sh tests/vm/*.sh) \
  && bon "shellcheck vm/, publication/, tests/vm/" || faux "shellcheck vm/, publication/, tests/vm/"

I="$D/vm/install.sh"
attendu "aide : code 0" 0 "^Hangar installer" -- bash "$I" help
attendu "action inconnue : aide, code 2" 2 "Unknown option or action: frobnicate" -- bash "$I" frobnicate
attendu "option inconnue : code 2" 2 "Unknown option or action: --nope" -- bash "$I" status --nope
if [[ "$(id -u)" -ne 0 ]]; then
  attendu "sans root : refus, code 1" 1 "^Failed: Run this installer as root \(sudo\)\.$" -- bash "$I" install --yes
fi
attendu "lu sur l'entrée standard sans action : install (refus sans root ou contrôles)" 1 "Failed:" -- bash -c "bash < '$I'"

# Fichier des versions d'essai : 1.0.0, 1.1.0, 1.2.0 (minimumFrom 1.1.0), 1.3.0 sans empreinte.
dg() { printf 'sha256:%064d' "$1"; }
cat > "$T/versions.json" <<EOF
{"schemaVersion": 1, "latest": "1.2.0", "releases": [
 {"version": "1.0.0", "minimumFrom": "1.0.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.0.0", "digest": "$(dg 1)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.0.0", "digest": "$(dg 2)"}, "postgres": {"reference": "docker.io/library/postgres:17.5", "digest": "$(dg 3)"}, "proxy": {"reference": "docker.io/library/nginx:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.1.0", "minimumFrom": "1.0.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.1.0", "digest": "$(dg 5)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.1.0", "digest": "$(dg 2)"}, "postgres": {"reference": "docker.io/library/postgres:17.5", "digest": "$(dg 3)"}, "proxy": {"reference": "docker.io/library/nginx:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.2.0", "minimumFrom": "1.1.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.2.0", "digest": "$(dg 6)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.2.0", "digest": "$(dg 2)"}, "postgres": {"reference": "docker.io/library/postgres:18.1", "digest": "$(dg 7)"}, "proxy": {"reference": "docker.io/library/nginx:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.3.0-rc.1", "minimumFrom": "1.0.0", "images": {}},
 {"version": "1.4.0", "channel": "beta", "minimumFrom": "1.0.0", "images": {}}
]}
EOF
resolve() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VERSIONS_JSON="$2"; shift 2; resolve_release "$@"' _ "$I" "$T/versions.json" "$@"; }
attendu "dernière version stable choisie (préversion et canal beta ignorés)" 0 "^VERSION=1\.2\.0" -- resolve "" "" ""
attendu "images tirées par empreinte" 0 "IMG_BACKEND=reg\.example\.org/hangar/hangar-backend@$(dg 6)" -- resolve "" "" ""
attendu "registre remplacé (--registry <hôte>/<chemin>, comme image.registry du chart)" 0 \
  "IMG_FRONTEND=10\.0\.2\.2:5000/hangar/hangar-frontend@" -- resolve "" "1.1.0" "10.0.2.2:5000/hangar"
attendu "--registry : le chemin n'est jamais doublé" 0 "IMG_BACKEND=mirror\.example\.org/a/b/hangar-backend@" -- resolve "" "1.1.0" "mirror.example.org/a/b"
# D-043 : PostgreSQL et nginx sont les images officielles de Docker Hub, tirées par l'empreinte du fichier des versions ;
# --registry ne vaut que pour les images de Hangar.
attendu "PostgreSQL : image officielle tirée par empreinte" 0 "IMG_POSTGRES=docker\.io/library/postgres@$(dg 3)" -- resolve "" "1.1.0" ""
attendu "nginx : image officielle tirée par empreinte" 0 "IMG_PROXY=docker\.io/library/nginx@$(dg 4)" -- resolve "" "1.1.0" ""
attendu "--registry ne déplace pas PostgreSQL" 0 "IMG_POSTGRES=docker\.io/library/postgres@$(dg 3)" -- resolve "" "1.1.0" "mirror.example.org/a/b"
attendu "--registry ne déplace pas nginx" 0 "IMG_PROXY=docker\.io/library/nginx@$(dg 4)" -- resolve "" "1.1.0" "mirror.example.org/a/b"
attendu "version majeure de PostgreSQL lue dans l'étiquette officielle" 0 "POSTGRES_MAJOR=18" -- resolve "" "1.2.0" ""
# Mise à jour depuis 0.1.0 (références ghcr.io, D-043) : c'est l'installeur en place, celui de 0.1.0, qui lit l'entrée
# suivante et tire ses images ; il doit tirer les mêmes images, de Docker Hub, que celles que l'installeur nouveau écrit
# dans le fichier Compose, sans voir de changement de version majeure de PostgreSQL. Joué si l'étiquette v0.1.0 est là.
if git -C "$D" cat-file -e v0.1.0:vm/install.sh 2>/dev/null; then
  git -C "$D" show v0.1.0:vm/install.sh > "$T/install-0.1.0.sh"
  cat > "$T/transition.json" <<EOF
{"schemaVersion": 1, "latest": "0.1.1", "releases": [
 {"version": "0.1.0", "minimumFrom": "0.1.0", "images": {"backend": {"reference": "ghcr.io/example/hangar/hangar-backend:0.1.0", "digest": "$(dg 21)"}, "frontend": {"reference": "ghcr.io/example/hangar/hangar-frontend:0.1.0", "digest": "$(dg 22)"}, "postgres": {"reference": "ghcr.io/example/hangar/postgres:17.5", "digest": "$(dg 23)"}, "proxy": {"reference": "ghcr.io/example/hangar/proxy:1.28.0", "digest": "$(dg 24)"}}},
 {"version": "0.1.1", "minimumFrom": "0.1.0", "images": {"backend": {"reference": "ghcr.io/example/hangar/hangar-backend:0.1.1", "digest": "$(dg 25)"}, "frontend": {"reference": "ghcr.io/example/hangar/hangar-frontend:0.1.1", "digest": "$(dg 26)"}, "postgres": {"reference": "docker.io/library/postgres:17.5", "digest": "$(dg 23)"}, "proxy": {"reference": "docker.io/library/nginx:1.28.0", "digest": "$(dg 24)"}}}
]}
EOF
  res() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VERSIONS_JSON="$2"; shift 2; resolve_release "$@"' _ "$1" "$T/transition.json" "${@:2}" \
    | grep -E '^(IMG_POSTGRES|IMG_PROXY|POSTGRES_MAJOR)='; }
  avant="$(res "$T/install-0.1.0.sh" "" "0.1.0" "")"
  ancien="$(res "$T/install-0.1.0.sh" "0.1.0" "0.1.1" "")"
  nouveau="$(res "$I" "" "0.1.1" "")"
  if grep -qx "POSTGRES_MAJOR=17" <<<"$avant" && [[ "$ancien" == "$nouveau" ]] \
     && grep -qx "IMG_POSTGRES=docker.io/library/postgres@$(dg 23)" <<<"$nouveau" \
     && grep -qx "IMG_PROXY=docker.io/library/nginx@$(dg 24)" <<<"$nouveau" && grep -qx "POSTGRES_MAJOR=17" <<<"$nouveau"; then
    bon "mise à jour 0.1.0 → 0.1.1 : l'installeur 0.1.0 tire PostgreSQL et nginx de Docker Hub, comme l'écrit le nouveau ; PostgreSQL 17 des deux côtés"
  else
    faux "mise à jour 0.1.0 → 0.1.1 : images différentes ($(tr '\n' ' ' <<<"$ancien")≠ $(tr '\n' ' ' <<<"$nouveau"))"
  fi
fi
# Options : --registry et --timeout contrôlés avant toute action (essai X-013).
opts() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; shift; LOG_DIR=/nonexistent LOG_FILE=/nonexistent/x; parse_args install "$@"; apply_options; echo "REG=$REGISTRY_ T=$HEALTH_TIMEOUT"' _ "$I" "$@"; }
attendu "--timeout absent : 1800 s" 0 "T=1800$" -- opts
attendu "--timeout 2400 retenu" 0 "T=2400$" -- opts --timeout 2400
attendu "--timeout invalide refusé, code 2" 2 "^Failed: --timeout: use a number of seconds between 60 and 86400\.$" -- opts --timeout 10
attendu "--registry avec https:// refusé, code 2" 2 "^Failed: --registry: use <host\[:port\]>/<path>" -- opts --registry https://reg.example.org/hangar
attendu "--registry sans chemin refusé, code 2" 2 "^Failed: --registry: use" -- opts --registry reg.example.org:5000
attendu "--registry hôte/chemin retenu" 0 "REG=reg\.example\.org:5000/hangar T=" -- opts --registry reg.example.org:5000/hangar/
# Délai des mises à jour (RG-INSTALLATION-042 ; R-I-38) : 600 s par défaut, 60 à 86 400, sinon code 2 ; variable
# HANGAR_UPDATE_TIMEOUT ; gardé dans install.conf ; une installation d'avant ce réglage prend 600 s.
optsu() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; shift; LOG_DIR=/nonexistent LOG_FILE=/nonexistent/x; parse_args install "$@"; apply_options; echo "T=$HEALTH_TIMEOUT U=$UPDATE_TIMEOUT"' _ "$I" "$@"; }
attendu "--update-timeout absent : 600 s (et --timeout reste 1800 s)" 0 "^T=1800 U=600$" -- env -u HANGAR_UPDATE_TIMEOUT bash -c "$(declare -f optsu); I='$I'; optsu"
attendu "--update-timeout 120 retenu" 0 "U=120$" -- optsu --update-timeout 120
attendu "--update-timeout 30 refusé, code 2" 2 "^Failed: --update-timeout: use a number of seconds between 60 and 86400\.$" -- optsu --update-timeout 30
attendu "--update-timeout 90000 refusé, code 2" 2 "^Failed: --update-timeout: use a number of seconds between 60 and 86400\.$" -- optsu --update-timeout 90000
attendu "--update-timeout non numérique refusé, code 2" 2 "^Failed: --update-timeout: use a number" -- optsu --update-timeout 10m
attendu "HANGAR_UPDATE_TIMEOUT=900 retenu sans l'option" 0 "U=900$" -- env HANGAR_UPDATE_TIMEOUT=900 bash -c "$(declare -f optsu); I='$I'; optsu"
attendu "l'option l'emporte sur HANGAR_UPDATE_TIMEOUT" 0 "U=240$" -- env HANGAR_UPDATE_TIMEOUT=900 bash -c "$(declare -f optsu); I='$I'; optsu --update-timeout 240"
conf() { # <contenu d'install.conf> [options…] : relit la configuration, applique les options, la réécrit
  local c="$1"; shift
  mkdir -p "$T/conf"; printf '%s\n' "$c" > "$T/conf/install.conf"
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; CONF_DIR="$2"; CONF_FILE="$2/install.conf"; shift 2; LOG_DIR=/nonexistent
    parse_args update "$@"; load_conf; apply_options; save_conf; echo "U=$UPDATE_TIMEOUT"; grep "^UPDATE_TIMEOUT=" "$CONF_FILE"' _ "$I" "$T/conf" "$@"
}
attendu "install.conf d'avant ce réglage (sans UPDATE_TIMEOUT) : 600 s" 0 "^U=600$" -- env -u HANGAR_UPDATE_TIMEOUT bash -c "$(declare -f conf); T='$T'; I='$I'; conf 'HEALTH_TIMEOUT=300'"
attendu "UPDATE_TIMEOUT=120 relu d'install.conf" 0 "^U=120$" -- conf $'HEALTH_TIMEOUT=300\nUPDATE_TIMEOUT=120'
attendu "UPDATE_TIMEOUT gardé dans install.conf" 0 "^UPDATE_TIMEOUT=120$" -- conf $'UPDATE_TIMEOUT=120'
# Le délai des mises à jour borne l'attente de la nouvelle version, le redémarrage après une sauvegarde impossible et le
# retour arrière ; le délai de l'installation (--timeout) n'y est plus.
for f in do_update restore_backup; do
  corps="$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f "$2"' _ "$I" "$f")"
  if grep -q 'HEALTH_TIMEOUT' <<<"$corps"; then faux "$f utilise encore le délai de l'installation (HEALTH_TIMEOUT)"
  else bon "$f : aucun délai de l'installation"; fi
done
[[ "$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f do_update' _ "$I" | grep -c 'wait_healthy "$UPDATE_TIMEOUT"')" == 2 ]] \
  && bon "do_update : nouvelle version et redémarrage après sauvegarde impossible bornés par UPDATE_TIMEOUT" \
  || faux "do_update : deux attentes bornées par UPDATE_TIMEOUT attendues"
# Retour arrière simulé : la configuration de la sauvegarde (relue) ne change pas le délai de l'opération en cours.
restaure() {
  mkdir -p "$T/restaure"; : > "$T/restaure/database.dump"
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; LOG_FILE=/dev/null; OPT="$2"; DATA_DIR="$2/data"; mkdir -p "$DATA_DIR/hangar/tls.restore/tls"
    check_backup() { :; }; tar() { :; }; docker() { :; }; compose() { :; }; render_proxy() { :; }; ln() { :; }; mv() { :; }
    rm() { :; }; rmdir() { :; }; mkdir() { :; }; load_conf() { UPDATE_TIMEOUT=999; HEALTH_TIMEOUT=1800; }
    wait_healthy() { echo "attente $1 s"; }; UPDATE_TIMEOUT=120
    restore_backup "$2" 1.0.0' _ "$I" "$T/restaure"
}
attendu "retour arrière : redémarrage de l'ancienne version borné par --update-timeout (120 s)" 0 "^attente 120 s$" -- restaure

# Renvois au guide de mise à jour (RG-INSTALLATION-041 ; R-I-36, R-I-37) : adresse du site marquée, sinon nom de la page.
guide() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; upgrade_guide "$2"' _ "$@"; }
attendu "installeur non marqué : nom de la page « Upgrade Hangar » et section" 0 \
  '^the page "Upgrade Hangar" of the Hangar documentation \(install/upgrade#postgresql\)$' -- guide "$I" postgresql
corps="$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f do_update do_rollback do_recover' _ "$I")"
grep -q 'upgrade guide' <<<"$corps" && faux "un message nomme encore « the upgrade guide » sans dire où" || bon "aucun « upgrade guide » sans adresse"
grep -qF 'see $(upgrade_guide postgresql).' <<<"$corps" && bon "PostgreSQL d'une autre version majeure : renvoi #postgresql" || faux "renvoi #postgresql absent"
[[ "$(grep -c 'upgrade_guide rollback-failed' <<<"$corps")" == 2 ]] && bon "retour arrière impossible (automatique et à la demande) : renvoi #rollback-failed" || faux "renvoi #rollback-failed absent"
grep -qF 'upgrade_guide rollback)' <<<"$corps" && bon "mise à jour interrompue par l'arrêt de la machine : renvoi #rollback" || faux "renvoi #rollback absent"
# Mise à jour interrompue (do_recover simulé) : le détail de status.json renvoie à la section #rollback.
recup() { # <installeur>
  mkdir -p "$T/recup/data/hangar/update" "$T/recup/proxy/state" "$T/recup/sauv"
  printf '{"state": "updating", "fromVersion": "1.0.0", "toVersion": "1.1.0"}' > "$T/recup/data/hangar/update/status.json"
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; R="$2"; need_root() { :; }; load_conf() { DATA_DIR="$R/data"; }; apply_options() { :; }
    LOCK_FILE="$R/verrou" PROXY_DIR="$R/proxy" BACKUP_ROOT="$R/sauv"; installed_version() { echo 1.1.0; }
    do_recover' _ "$1" "$T/recup" || true
  python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["detail"])' "$T/recup/data/hangar/update/status.json"
}
attendu "mise à jour interrompue, installeur non marqué : « … see the page \"Upgrade Hangar\" … (install/upgrade#rollback). »" 0 \
  'see the page "Upgrade Hangar" of the Hangar documentation \(install/upgrade#rollback\)\.$' -- recup "$I"
# Clé de chiffrement créée par l'installation : marquée « createdBy: installation » (RG-INSTALLATION-008 ; R-I-35).
corps="$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f do_install' _ "$I")"
if cle="$(sed -n "s/.*printf '\({\"createdBy\".*}\)\\\\n'.*/\1/p" <<<"$corps")" && [[ -n "$cle" ]] \
   && python3 -I -c 'import json,sys; d=json.loads(sys.argv[1].replace("%s","QUJD")); assert d["createdBy"]=="installation" and d["active"]=="k1" and d["keys"][0]["id"]=="k1"' "$cle"; then
  bon "keys.json créé par install : « \"createdBy\": \"installation\" », clé k1"
else faux "keys.json créé par install sans le marqueur createdBy"; fi
grep -q 'if \[\[ ! -f $KEYS_FILE \]\]' <<<"$corps" && bon "keys.json posé avant l'installation : gardé tel quel (ni remplacé ni marqué)" || faux "keys.json existant : garde absente"

# Fichier des versions lu par Hangar (RG-ADMIN-120, D-040) : celui de l'installation (--versions-url, install.conf, sinon
# DEFAULT_VERSIONS_URL), passé au serveur par HANGAR_UPDATES_DEFAULT_URL ; une VM installée sur un fichier des versions
# privé ne lit pas le fichier public par défaut de l'image. Rendu du fichier Compose de la version, relu.
compose_vm() { # <contenu d'install.conf> [DEFAULT_VERSIONS_URL] [options…]
  local c="$1" defaut="$2"; shift 2
  rm -rf "$T/cv"; mkdir -p "$T/cv/v"; printf '%s\n' "$c" > "$T/cv/install.conf"
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; CONF_DIR="$2"; CONF_FILE="$2/install.conf"; DEFAULT_VERSIONS_URL="$3"; shift 3
    LOG_DIR=/nonexistent; parse_args update "$@"; load_conf; apply_options
    REL_IMG_BACKEND=b REL_IMG_FRONTEND=f REL_IMG_POSTGRES=p REL_IMG_PROXY=x REL_POSTGRES_MAJOR=17
    render_compose "$CONF_DIR/v"; grep -E "^      HANGAR_UPDATES_DEFAULT_URL: " "$CONF_DIR/v/compose.yml"' _ "$I" "$T/cv" "$defaut" "$@"
}
attendu "VERSIONS_URL d'install.conf (fichier privé) : HANGAR_UPDATES_DEFAULT_URL du serveur" 0 \
  '^      HANGAR_UPDATES_DEFAULT_URL: "https://versions\.example\.org/hangar/versions\.json"$' -- \
  compose_vm 'VERSIONS_URL=https://versions.example.org/hangar/versions.json' 'https://hangar.example.net/releases/versions.json'
attendu "--versions-url l'emporte sur install.conf" 0 \
  '^      HANGAR_UPDATES_DEFAULT_URL: "https://interne\.example\.org/v\.json"$' -- \
  compose_vm 'VERSIONS_URL=https://versions.example.org/hangar/versions.json' '' --versions-url https://interne.example.org/v.json
attendu "sans adresse retenue : DEFAULT_VERSIONS_URL de l'installeur publié" 0 \
  '^      HANGAR_UPDATES_DEFAULT_URL: "https://hangar\.example\.net/releases/versions\.json"$' -- \
  compose_vm 'HEALTH_TIMEOUT=300' 'https://hangar.example.net/releases/versions.json'
attendu "« \$ » doublé pour Compose, « \" » échappé" 0 \
  '^      HANGAR_UPDATES_DEFAULT_URL: "https://v\.example\.org/a\$\$b\\"c\.json"$' -- \
  compose_vm 'VERSIONS_URL=https://v.example.org/a$b"c.json' ''

# Échec d'une image : la référence fautive et la réponse de Docker à l'écran ; ce qui reste dit exactement (essai X-013).
mkdir -p "$T/bin"; printf '#!/bin/sh\necho "Error response from daemon: Get \\"https://reg.example.org/v2/\\": dial tcp: lookup reg.example.org: no such host" >&2\nexit 1\n' > "$T/bin/docker"; chmod +x "$T/bin/docker"
tirer() { PATH="$T/bin:$PATH" HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; LOG_FILE=/dev/null; REL_IMG_BACKEND=reg.example.org/hangar/hangar-backend@sha256:abc REL_IMG_FRONTEND=x REL_IMG_POSTGRES=x REL_IMG_PROXY=x; DOCKER_INSTALLED="$2"; pull_images || { echo "$(pull_failure 1.1.0) $(nothing_installed)"; exit 1; }' _ "$I" "$@"; }
attendu "image refusée : référence et réponse de Docker affichées" 1 "^Cannot download the image reg\.example\.org/hangar/hangar-backend@sha256:abc of Hangar 1\.1\.0: Error response from daemon: .*no such host\. .*--registry" -- tirer ""
echec_pg() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; REL_IMG_BACKEND=b REL_IMG_FRONTEND=f REL_IMG_POSTGRES=docker.io/library/postgres@sha256:abc REL_IMG_PROXY=p; PULL_REF=$REL_IMG_POSTGRES PULL_ERROR="toomanyrequests"; pull_failure 1.1.0' _ "$I"; }
attendu "PostgreSQL refusé : pas de renvoi à --registry, qui ne vaut que pour les images de Hangar (D-043)" 0 \
  "^Cannot download the image docker\.io/library/postgres@sha256:abc of Hangar 1\.1\.0: toomanyrequests\. Check that this machine reaches the registry and trusts its certificate\.$" -- echec_pg
attendu "rien posé : « Nothing was installed. »" 1 "Nothing was installed\.$" -- tirer ""
attendu "Docker posé : « Docker 28.0.1 was installed and is kept; Hangar was not installed. »" 1 "Docker 28\.0\.1 was installed and is kept; Hangar was not installed\.$" -- tirer 28.0.1
attendu "action token connue (aide)" 0 "token +Show the setup token again" -- bash "$I" help
attendu "version majeure de PostgreSQL lue" 0 "POSTGRES_MAJOR=18" -- resolve "" "1.2.0" ""
attendu "saut au-dessus de minimumFrom refusé (RG-INSTALLATION-025)" 1 "^Update to 1\.1\.0 first\.$" -- resolve "1.0.0" "1.2.0" ""
# Déjà à jour (essai public 0.1.1) : pas un refus. Même version demandée, ou aucune demandée et rien de plus récent.
attendu "même version demandée : déjà à jour, code 0" 0 "^UP_TO_DATE=1\.1\.0$" -- resolve "1.1.0" "1.1.0" ""
attendu "sans --to, dernière version installée : déjà à jour, code 0" 0 "^UP_TO_DATE=1\.2\.0$" -- resolve "1.2.0" "" ""
attendu "sans --to, installée plus récente que le fichier : déjà à jour, code 0" 0 "^UP_TO_DATE=1\.5\.0$" -- resolve "1.5.0" "" ""
# update de bout en bout, l'hôte simulé : message neutre, code 0, rien de changé (ni téléchargement, ni sauvegarde).
maj() { # <installée> [options…]
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VJ="$2"; A="$3"; shift 3
    need_root() { :; }; open_log() { :; }; lock() { :; }; load_conf() { return 0; }; log() { :; }
    installed_version() { echo "$A"; }; fetch_versions() { VERSIONS_JSON="$VJ"; }
    pull_images() { echo "TOUCHE: pull"; return 1; }; backup_now() { echo "TOUCHE: backup"; return 1; }
    DATA_DIR=/nonexistent; LOG_DIR=/nonexistent; parse_args update "$@"; apply_options; do_update' _ "$I" "$T/versions.json" "$@"
}
attendu "update déjà à jour : « Hangar 1.2.0 is already up to date. », code 0" 0 "^Hangar 1\.2\.0 is already up to date\.$" -- maj 1.2.0
if maj 1.2.0 2>&1 | grep -qE "TOUCHE|Failed"; then faux "update déjà à jour : quelque chose a été fait ou refusé"; else bon "update déjà à jour : rien téléchargé, rien sauvegardé"; fi
attendu "update --to la version installée : déjà à jour, code 0" 0 "^Hangar 1\.1\.0 is already up to date\.$" -- maj 1.1.0 --to 1.1.0
attendu "update --to une version plus ancienne : refus, code 1" 1 "^Failed: Hangar 1\.0\.0 is older than the installed version \(1\.1\.0\)\.$" -- maj 1.1.0 --to 1.0.0
attendu "retour vers une version plus ancienne refusé" 1 "older than the installed version" -- resolve "1.2.0" "1.1.0" ""
attendu "version absente du fichier refusée (RG-INSTALLATION-030)" 1 "^Hangar 9\.9\.9 is not in the versions file\.$" -- resolve "1.0.0" "9.9.9" ""
attendu "préversion jamais installée" 1 "is not in the versions file" -- resolve "" "1.3.0-rc.1" ""
python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); del d["releases"][1]["images"]["backend"]["digest"]; json.dump(d,open(sys.argv[1],"w"))' "$T/versions.json"
attendu "image sans empreinte refusée" 1 "no image 'backend' with a sha256 digest for 1\.1\.0" -- resolve "1.0.0" "1.1.0" ""

# Demande de mise à jour falsifiée (R-I-19) : refusée avant toute action.
mkdir -p "$T/data/hangar/update"
take() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; DATA_DIR="$2"; LOG_DIR=/nonexistent; take_request; echo "$OPT_REQ_ID $OPT_TO $OPT_REQ_BY"' _ "$I" "$T/data"; }
printf '{"id": "6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11", "version": "1.1.0; rm -rf /", "requestedBy": "admin", "requestedAt": "2026-12-22T10:00:00Z"}' > "$T/data/hangar/update/request.json"
attendu "demande falsifiée (version) refusée et retirée" 1 "Refused update request: invalid request" -- take
[[ ! -e "$T/data/hangar/update/request.json" ]] && bon "demande refusée retirée (la demande n'est jamais rejouée)" || faux "demande refusée encore là"
printf '{"id": "6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11", "version": "1.1.0", "requestedBy": "admin", "requestedAt": "2026-12-22T10:00:00Z"}' > "$T/data/hangar/update/request.json"
attendu "demande valable lue" 0 "^6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11 1\.1\.0 admin$" -- take

# status (essai X-013, 2e) : le service systemd ne reste pas en échec quand Hangar tourne ; « Health » dit OK, STARTING
# ou NOT OK ; jamais « Service: failed » à côté de « Health: OK ». Docker et systemd sont simulés.
statut() { # <état systemd> <états des conteneurs (une ligne par service, « ; » entre lignes)> <sain 0|1>
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; SVC="$2"; ETATS="$3"; SAIN="$4"; T="$5"
    load_conf() { return 0; }; apply_options() { :; }; installed_version() { echo 9.9.9; }; log() { :; }
    am_root() { return 0; }; setup_state() { echo required; }; healthy() { [[ $SAIN == 1 ]]; }
    compose() { tr ";" "\n" <<< "$ETATS"; }
    systemctl() { case "$1" in
        is-active) cat "$T/svc" 2>/dev/null || echo "$SVC" ;; is-enabled) echo enabled ;;
        start) echo active > "$T/svc"; echo "start $2" >> "$T/appels" ;; reset-failed) echo "reset $2" >> "$T/appels" ;; esac; }
    HOSTNAME_=hangar.example.org HTTPS_PORT=443 PROXY_DIR="$T/proxy" OPT=/opt/hangar PROJECT=hangar
    do_status' _ "$I" "$@" "$T/statut"
}
sains="postgres running healthy;backend running healthy;frontend running healthy;proxy running healthy"
mkdir -p "$T/statut"; rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : service en échec mais Hangar sain → service relancé, « Service: active », « Health: OK », code 0" 0 \
  "Service: active, enabled at boot" -- statut failed "$sains" 1
grep -q "^start hangar.service$" "$T/statut/appels" 2>/dev/null && bon "status : hangar.service relancé (état recalculé)" || faux "status : service en échec laissé tel quel"
rm -f "$T/statut/svc" "$T/statut/appels"
out="$(statut failed "$sains" 1 2>&1 || true)"
if grep -q "Service: failed" <<<"$out" && grep -q "Health: OK" <<<"$out"; then faux "status se contredit : ${out:0:300}"; else bon "status : jamais « Service: failed » avec « Health: OK »"; fi
rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : serveur encore « starting » → « Health: STARTING », suivre les journaux, code 1" 1 \
  "Health: STARTING .*logs -f backend" -- statut active "postgres running healthy;backend running starting;frontend running healthy;proxy running healthy" 0
attendu "status : serveur arrêté → « Health: NOT OK », code 1" 1 \
  "Health: NOT OK" -- statut active "postgres running healthy;backend exited ;frontend running healthy;proxy running healthy" 0
rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : service en échec et serveur arrêté → pas relancé, « Service: failed », « Health: NOT OK »" 1 \
  "Service: failed.*" -- statut failed "postgres running healthy;backend exited ;frontend running healthy;proxy running healthy" 0
[[ ! -e "$T/statut/appels" ]] && bon "status : rien relancé quand Hangar ne tourne pas" || faux "status : relance alors que Hangar est arrêté"
unite="$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f render_units' _ "$I")"
grep -q -- "--wait" <<<"$unite" && faux "hangar.service attend encore la santé (--wait)" || bon "hangar.service n'attend pas la santé des conteneurs (pas de --wait)"

# Pipeline : installeur marqué, fichier des versions, garde de publication.
P="$D/publication"
attendu "installeur marqué de sa version" 0 "installeur 2\.0\.0" -- "$P/installeur.sh" 2.0.0 --sortie "$T/pub/2.0.0" --versions-url https://site.example.org/releases/versions.json
grep -q '^HANGAR_INSTALLER_VERSION="2.0.0"$' "$T/pub/2.0.0/install.sh" && grep -q '^DEFAULT_VERSIONS_URL="https://site.example.org/releases/versions.json"$' "$T/pub/2.0.0/install.sh" \
  && bon "version et adresse du fichier des versions posées" || faux "marquage absent"
grep -q '^DEFAULT_SITE_URL=""$' "$T/pub/2.0.0/install.sh" && bon "sans --site-url : adresse du site laissée vide" || faux "adresse du site posée sans --site-url"
attendu "installeur marqué de l'adresse du site (--site-url)" 0 "installeur 2\.0\.1" -- "$P/installeur.sh" 2.0.1 --sortie "$T/pub/2.0.1" \
  --versions-url https://site.example.org/releases/versions.json --site-url https://site.example.org/
grep -q '^DEFAULT_SITE_URL="https://site.example.org"$' "$T/pub/2.0.1/install.sh" && bon "adresse du site posée (sans / final)" || faux "adresse du site absente"
attendu "installeur marqué : renvoi à <site>/docs/install/upgrade#postgresql" 0 '^https://site\.example\.org/docs/install/upgrade#postgresql$' -- guide "$T/pub/2.0.1/install.sh" postgresql
attendu "installeur marqué : renvoi à <site>/docs/install/upgrade#rollback-failed" 0 '^https://site\.example\.org/docs/install/upgrade#rollback-failed$' -- guide "$T/pub/2.0.1/install.sh" rollback-failed
attendu "mise à jour interrompue, installeur marqué : « … see https://site.example.org/docs/install/upgrade#rollback. »" 0 \
  "see https://site\.example\.org/docs/install/upgrade#rollback\.$" -- recup "$T/pub/2.0.1/install.sh"
attendu "--site-url invalide refusée" 1 "--site-url : adresse invalide" -- "$P/installeur.sh" 2.0.2 --sortie "$T/pub/2.0.2" --site-url 'https://x.example.org/a b'
attendu "--site-url avec une ancre refusée" 1 "--site-url : adresse invalide" -- "$P/installeur.sh" 2.0.2 --sortie "$T/pub/2.0.2" --site-url 'https://x.example.org/#x'
attendu "--site-url avec « & » refusée (remplacement de sed)" 1 "--site-url : adresse invalide" -- "$P/installeur.sh" 2.0.2 --sortie "$T/pub/2.0.2" --site-url 'https://x.example.org/?a&b'
( cd "$T/pub/2.0.0" && sha256sum -c --quiet install.sh.sha256 ) && bon "somme SHA-256 de l'installeur juste" || faux "somme fausse"
printf '{"backend": {"reference": "reg.example.org/hangar/hangar-backend:2.0.0", "digest": "%s"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:2.0.0", "digest": "%s"}, "postgres": {"reference": "docker.io/library/postgres:17.5", "digest": "%s"}, "proxy": {"reference": "docker.io/library/nginx:1.28.0", "digest": "%s"}}' \
  "$(dg 11)" "$(dg 12)" "$(dg 13)" "$(dg 14)" > "$T/pub/2.0.0/images.json"
ajout=(--fichier "$T/pub/versions.json" --version 2.0.0 --images "$T/pub/2.0.0/images.json" --installeur-url https://site.example.org/releases/2.0.0/install.sh
       --installeur-sha256 "$(cut -d' ' -f1 "$T/pub/2.0.0/install.sh.sha256")" --notes https://site.example.org/releases/2.0.0 --date 2026-12-22)
attendu "entrée ajoutée au fichier des versions" 0 "2\.0\.0 ajoutée" -- "$P/fichier-versions.sh" ajouter "${ajout[@]}"
attendu "fichier des versions conforme au schéma" 0 "OK" -- "$P/fichier-versions.sh" verifier "$T/pub/versions.json"
attendu "version déjà présente refusée (jamais remplacée)" 1 "déjà dans" -- "$P/fichier-versions.sh" ajouter "${ajout[@]}"
printf '{"schemaVersion": 2, "releases": []}' > "$T/mauvais.json"
attendu "fichier d'un autre schemaVersion refusé" 1 "schemaVersion" -- "$P/fichier-versions.sh" verifier "$T/mauvais.json"
attendu "installeur lit le même format (HANGAR 2.0.0)" 0 "^VERSION=2\.0\.0" -- \
  env HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VERSIONS_JSON="$2"; resolve_release "" "" ""' _ "$I" "$T/pub/versions.json"
attendu "publication vers un registre extérieur coupée (D-034)" 0 "^Publishing is disabled \(D-034\)\. Nothing was sent to ghcr\.io/example\.$" -- \
  env -u HANGAR_PUBLIER "$P/images.sh" 2.0.0 --registre ghcr.io/example --sortie "$T/pub/x"
[[ ! -e "$T/pub/x/images.json" ]] && bon "rien construit ni poussé quand la publication est coupée" || faux "images.json écrit malgré D-034"

exit "$r"
