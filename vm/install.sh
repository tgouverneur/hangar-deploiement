#!/usr/bin/env bash
# Hangar installer for a Debian or Ubuntu VM.
#
#   curl -fsSL <site>/install.sh | sudo bash -s -- [options]          install (default when read from standard input)
#   sudo bash install.sh <install|update|rollback|backup|status|token|uninstall|help> [options]
#
# Textes affichés en anglais, commentaires en français comme le reste du dépôt. Aucun secret n'est affiché ni journalisé : le mot de
# passe de la base reste dans /etc/hangar/hangar.env (0600) ; le jeton de setup est lu dans le journal du serveur et
# affiché sur le terminal seulement.
#
# Disposition :
#   /opt/hangar/versions/<X.Y.Z>/   compose.yml, images.env, install.sh de cette version (vérifié par sa somme SHA-256)
#   /opt/hangar/current, previous   liens vers la version en service et la précédente
#   /opt/hangar/bin/install.sh      lien vers l'installeur de la version en service (appelé par hangar-update.service)
#   /opt/hangar/proxy/              configuration du proxy HTTPS ; proxy/state/maintenance : page de maintenance active
#   /etc/hangar/                    install.conf, hangar.env (secrets), keys.json (clés de chiffrement des secrets)
#   <data-dir>/postgres             données de PostgreSQL
#   <data-dir>/hangar               dossier de données du serveur (HANGAR_DATA_DIR) : blobs/, tls/ (certificat posé par
#                                   le serveur), update/ (request.json, status.json : demandes de mise à jour)
#   /var/backups/hangar/            sauvegardes
#   /var/log/hangar/installer.log   journal de l'installeur (sans secret)
#
# Codes de sortie : 0 réussi ; 1 refusé ou échoué (le message dit ce qui a été posé, Docker compris) ; 2 usage ; 3 mise à
# jour échouée, version précédente rétablie ; 4 retour arrière échoué, Hangar arrêté ; 5 Hangar installé mais pas encore
# sain dans le délai : il continue de démarrer (status, token).

set -Eeuo pipefail
umask 022

# Posés par le pipeline de publication (publication/installeur.sh) ; « dev » dans le dépôt.
HANGAR_INSTALLER_VERSION="dev"
# Adresse par défaut du fichier des versions : https://hangar.espix.net/releases/versions.json dans l'installeur publié ;
# vide dans le dépôt (--versions-url obligatoire).
DEFAULT_VERSIONS_URL=""
# Adresse du site (renvois au guide de mise à jour) : https://hangar.espix.net dans l'installeur publié ; vide dans le dépôt.
DEFAULT_SITE_URL=""

CONF_DIR=/etc/hangar
CONF_FILE=$CONF_DIR/install.conf
ENV_FILE=$CONF_DIR/hangar.env
KEYS_FILE=$CONF_DIR/keys.json
OPT=/opt/hangar
PROXY_DIR=$OPT/proxy
BACKUP_ROOT=/var/backups/hangar
LOG_DIR=/var/log/hangar
LOG_FILE=$LOG_DIR/installer.log
LOCK_FILE=/run/hangar-installer.lock
PROJECT=hangar
SERVER_UID=10001
# Délai du contrôle de santé de l'installation, en secondes : --timeout (gardé dans install.conf), sinon
# HANGAR_HEALTH_TIMEOUT, sinon 1800 s (une petite machine lente a mis 1 119 s au premier démarrage).
HEALTH_TIMEOUT_DEFAULT=1800
HEALTH_TIMEOUT=""
# Délai de santé des mises à jour (nouvelle version, redémarrage après une sauvegarde impossible, retour arrière) :
# --update-timeout (gardé dans install.conf), sinon HANGAR_UPDATE_TIMEOUT, sinon 600 s ; une installation d'avant ce
# réglage (sans UPDATE_TIMEOUT dans install.conf) prend aussi 600 s.
UPDATE_TIMEOUT_DEFAULT=600
UPDATE_TIMEOUT=""
BACKUPS_KEPT=3

# ---------------------------------------------------------------------------------------------------------------------
# Sorties

ts() { date -u +%Y-%m-%dT%H:%M:%SZ; }
log() { [[ -d $LOG_DIR ]] && printf '%s %s\n' "$(ts)" "$*" >> "$LOG_FILE" 2>/dev/null || true; }
say() { printf '%s\n' "$*"; log "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; log "Warning: $*"; }
step() { STEP_N=$((STEP_N + 1)); say "[$STEP_N] $*"; }
STEP_N=0
die() {
  local code=$1; shift
  printf 'Failed: %s\n' "$*" >&2; log "Failed: $*"
  if [[ $code != 2 && -s $LOG_FILE && -r $LOG_FILE ]]; then printf 'Installer log: %s\n' "$LOG_FILE" >&2; fi
  exit "$code"
}
done_ok() { say "Done."; exit 0; }

on_error() {
  local code=$? line=$1
  printf 'Failed: unexpected error (line %s, code %s). Installer log: %s\n' "$line" "$code" "$LOG_FILE" >&2
  log "Failed: unexpected error (line $line, code $code)"
  exit 1
}
trap 'on_error $LINENO' ERR

usage() {
  cat <<'EOF'
Hangar installer

Usage: install.sh <action> [options]

Actions:
  install     Install Hangar on this machine (default when the script is read from standard input)
  update      Update Hangar: backup, update, health check, automatic rollback on failure
  rollback    Go back to the previous version and the backup taken before the last update
  backup      Back up the database and the configuration now
  status      Show the installed version, the services, the health check and the setup state
  token       Show the setup token again, as long as the setup is not finished
  uninstall   Remove Hangar (data and configuration are kept unless --purge)
  help        Show this help

Options:
  --hostname <name>         Name clients use to reach Hangar (default: this machine's full name)
  --http-port <port>        HTTP port, redirects to HTTPS (default: 80)
  --https-port <port>       HTTPS port (default: 443)
  --docker-ports <a>-<b>    Ports for docker repositories (default: 18000-18019, 100 ports at most)
  --data-dir <dir>          Data folder (default: /var/lib/hangar)
  --version <X.Y.Z>         Version to install (default: latest stable version)
  --to <X.Y.Z>              update: version to update to (default: latest stable version)
  --registry <host[:port]/path>
                            Where the Hangar images are: <registry>/hangar-backend and <registry>/hangar-frontend
                            (default: as in the versions file). Same value as image.registry of the Helm chart,
                            e.g. registry.example.org/hangar. PostgreSQL and nginx always come from the address
                            the versions file gives (Docker Hub for the public releases).
  --versions-url <url>      Address of the versions file
  --proxy <url>             Outgoing HTTP proxy for the installer and for Hangar
  --timeout <seconds>       How long the installation waits for Hangar to be healthy (default: 1800; kept)
  --update-timeout <seconds>
                            How long an update or a rollback waits for Hangar to be healthy; a new version that is
                            not healthy by then is rolled back (default: 600; kept)
  --purge                   uninstall: also delete data, configuration and backups
  --force                   install: try on a system that is not supported
  --yes                     Do not ask anything
EOF
}

# Renvoi au guide de mise à jour : son adresse sur le site marqué par la publication, sinon le nom de la page (aussi
# embarquée dans les écrans de Hangar).
upgrade_guide() { # <section>
  if [[ -n $DEFAULT_SITE_URL ]]; then printf '%s/docs/install/upgrade#%s' "${DEFAULT_SITE_URL%/}" "$1"
  else printf 'the page "Upgrade Hangar" of the Hangar documentation (install/upgrade#%s)' "$1"; fi
}

# ---------------------------------------------------------------------------------------------------------------------
# Options

ACTION=""
OPT_HOSTNAME="" OPT_HTTP="" OPT_HTTPS="" OPT_DOCKER="" OPT_DATA="" OPT_VERSION="" OPT_TO="" OPT_REGISTRY=""
OPT_VERSIONS_URL="" OPT_PROXY="" OPT_TIMEOUT="" OPT_UPDATE_TIMEOUT="" OPT_PURGE=0 OPT_FORCE=0 OPT_YES=0 OPT_REQ_BY="" OPT_REQ_ID="" OPT_FROM_REQUEST=0

parse_args() {
  while (($#)); do
    case "$1" in
      install|update|rollback|backup|status|token|uninstall|help|render|recover)
        [[ -z $ACTION ]] || { usage; exit 2; }
        ACTION=$1 ;;
      --hostname) OPT_HOSTNAME=${2:?}; shift ;;
      --http-port) OPT_HTTP=${2:?}; shift ;;
      --https-port) OPT_HTTPS=${2:?}; shift ;;
      --docker-ports) OPT_DOCKER=${2:?}; shift ;;
      --data-dir) OPT_DATA=${2:?}; shift ;;
      --version) OPT_VERSION=${2:?}; shift ;;
      --to) OPT_TO=${2:?}; shift ;;
      --registry) OPT_REGISTRY=${2:?}; shift ;;
      --versions-url) OPT_VERSIONS_URL=${2:?}; shift ;;
      --proxy) OPT_PROXY=${2:?}; shift ;;
      --timeout) OPT_TIMEOUT=${2:?}; shift ;;
      --update-timeout) OPT_UPDATE_TIMEOUT=${2:?}; shift ;;
      --requested-by) OPT_REQ_BY=${2:?}; shift ;;
      --request-id) OPT_REQ_ID=${2:?}; shift ;;
      --from-request) OPT_FROM_REQUEST=1 ;;
      --purge) OPT_PURGE=1 ;;
      --force) OPT_FORCE=1 ;;
      --yes|-y) OPT_YES=1 ;;
      -h|--help) ACTION=help ;;
      *) printf 'Unknown option or action: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    esac
    shift
  done
  if [[ -z $ACTION ]]; then
    # « install » par défaut quand le script est lu sur l'entrée standard (curl … | bash).
    if [[ ! -f ${BASH_SOURCE[0]:-} ]]; then ACTION=install; else usage >&2; exit 2; fi
  fi
}

# ---------------------------------------------------------------------------------------------------------------------
# Outils

is_version() { [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; }
is_port() { [[ $1 =~ ^[0-9]+$ ]] && (( $1 >= 1 && $1 <= 65535 )); }

need_root() { [[ $(id -u) -eq 0 ]] || die 1 "Run this installer as root (sudo)."; }
am_root() { [[ $(id -u) -eq 0 ]]; }

lock() {
  mkdir -p "$(dirname "$LOCK_FILE")"
  exec 9>>"$LOCK_FILE"
  if ! flock -n 9; then
    local pid; pid=$(cat "$LOCK_FILE.pid" 2>/dev/null || echo "?")
    die 1 "Another installer action is running (pid $pid)."
  fi
  printf '%s\n' "$$" > "$LOCK_FILE.pid"
}

open_log() {
  mkdir -p "$LOG_DIR"; chmod 0750 "$LOG_DIR"
  touch "$LOG_FILE"; chmod 0640 "$LOG_FILE"
  log "---- $ACTION (installer $HANGAR_INSTALLER_VERSION)"
}

# Confirmation : l'exploitant tape le nom d'hôte, sauf --yes.
confirm_hostname() {
  ((OPT_YES)) && return 0
  local answer=""
  # Sans terminal (service, tube sans tty) : refus net, rien n'est changé.
  if ! answer=$( { printf '%s\nType the host name (%s) to continue: ' "$1" "$HOSTNAME_" > /dev/tty && read -r a < /dev/tty && printf '%s' "$a"; } 2>/dev/null ); then
    die 1 "Confirmation needed: run again with --yes. Nothing was changed."
  fi
  [[ $answer == "$HOSTNAME_" ]] || die 1 "Not confirmed. Nothing was changed."
}

compose() {
  docker compose --project-name "$PROJECT" --env-file "$ENV_FILE" -f "$OPT/current/compose.yml" "$@"
}
compose_v() { # compose d'une version donnée
  local v=$1; shift
  docker compose --project-name "$PROJECT" --env-file "$ENV_FILE" -f "$OPT/versions/$v/compose.yml" "$@"
}

curl_get() { # un simple GET, agent « Hangar », rien d'autre ; par le mandataire réglé
  local args=(-fsSL --max-time 60 --retry 2 -A Hangar)
  [[ -n ${PROXY_:-} ]] && args+=(--proxy "$PROXY_")
  curl "${args[@]}" "$@"
}

# ---------------------------------------------------------------------------------------------------------------------
# Configuration retenue : /etc/hangar/install.conf, relue par les autres actions.

load_conf() {
  [[ -f $CONF_FILE ]] || return 1
  local k v
  while IFS='=' read -r k v; do
    case "$k" in
      HOSTNAME) HOSTNAME_=$v ;; HTTP_PORT) HTTP_PORT=$v ;; HTTPS_PORT) HTTPS_PORT=$v ;;
      DOCKER_FIRST) DOCKER_FIRST=$v ;; DOCKER_LAST) DOCKER_LAST=$v ;; DATA_DIR) DATA_DIR=$v ;;
      REGISTRY) REGISTRY_=$v ;; VERSIONS_URL) VERSIONS_URL=$v ;; PROXY) PROXY_=$v ;; HEALTH_TIMEOUT) HEALTH_TIMEOUT=$v ;;
      UPDATE_TIMEOUT) UPDATE_TIMEOUT=$v ;;
    esac
  done < "$CONF_FILE"
  return 0
}

save_conf() {
  install -d -m 0700 "$CONF_DIR"
  cat > "$CONF_FILE.tmp" <<EOF
HOSTNAME=$HOSTNAME_
HTTP_PORT=$HTTP_PORT
HTTPS_PORT=$HTTPS_PORT
DOCKER_FIRST=$DOCKER_FIRST
DOCKER_LAST=$DOCKER_LAST
DATA_DIR=$DATA_DIR
REGISTRY=$REGISTRY_
VERSIONS_URL=$VERSIONS_URL
PROXY=$PROXY_
HEALTH_TIMEOUT=$HEALTH_TIMEOUT
UPDATE_TIMEOUT=$UPDATE_TIMEOUT
EOF
  chmod 0600 "$CONF_FILE.tmp"; mv "$CONF_FILE.tmp" "$CONF_FILE"
}

apply_options() { # options de la ligne de commande par-dessus la configuration retenue
  [[ -n $OPT_HOSTNAME ]] && HOSTNAME_=$OPT_HOSTNAME
  [[ -n $OPT_HTTP ]] && HTTP_PORT=$OPT_HTTP
  [[ -n $OPT_HTTPS ]] && HTTPS_PORT=$OPT_HTTPS
  if [[ -n $OPT_DOCKER ]]; then
    [[ $OPT_DOCKER =~ ^([0-9]+)-([0-9]+)$ ]] || die 2 "--docker-ports: use <first>-<last>, for example 18000-18019."
    DOCKER_FIRST=${BASH_REMATCH[1]}; DOCKER_LAST=${BASH_REMATCH[2]}
  fi
  [[ -n $OPT_DATA ]] && DATA_DIR=$OPT_DATA
  [[ -n $OPT_REGISTRY ]] && REGISTRY_=$OPT_REGISTRY
  [[ -n $OPT_VERSIONS_URL ]] && VERSIONS_URL=$OPT_VERSIONS_URL
  [[ -n $OPT_PROXY ]] && PROXY_=$OPT_PROXY
  [[ -n $OPT_TIMEOUT ]] && HEALTH_TIMEOUT=$OPT_TIMEOUT
  [[ -n $OPT_UPDATE_TIMEOUT ]] && UPDATE_TIMEOUT=$OPT_UPDATE_TIMEOUT
  HOSTNAME_=${HOSTNAME_:-$(hostname -f 2>/dev/null || hostname)}
  HTTP_PORT=${HTTP_PORT:-80}; HTTPS_PORT=${HTTPS_PORT:-443}
  DOCKER_FIRST=${DOCKER_FIRST:-18000}; DOCKER_LAST=${DOCKER_LAST:-18019}
  DATA_DIR=${DATA_DIR:-/var/lib/hangar}
  VERSIONS_URL=${VERSIONS_URL:-$DEFAULT_VERSIONS_URL}
  REGISTRY_=${REGISTRY_:-}; PROXY_=${PROXY_:-}
  HEALTH_TIMEOUT=${HEALTH_TIMEOUT:-${HANGAR_HEALTH_TIMEOUT:-$HEALTH_TIMEOUT_DEFAULT}}
  [[ $HEALTH_TIMEOUT =~ ^[0-9]+$ ]] && (( HEALTH_TIMEOUT >= 60 && HEALTH_TIMEOUT <= 86400 )) \
    || die 2 "--timeout: use a number of seconds between 60 and 86400."
  UPDATE_TIMEOUT=${UPDATE_TIMEOUT:-${HANGAR_UPDATE_TIMEOUT:-$UPDATE_TIMEOUT_DEFAULT}}
  [[ $UPDATE_TIMEOUT =~ ^[0-9]+$ ]] && (( UPDATE_TIMEOUT >= 60 && UPDATE_TIMEOUT <= 86400 )) \
    || die 2 "--update-timeout: use a number of seconds between 60 and 86400."
  if [[ -n $REGISTRY_ ]]; then
    REGISTRY_=${REGISTRY_%/}
    [[ $REGISTRY_ =~ ^[A-Za-z0-9.-]+(:[0-9]+)?(/[a-z0-9._-]+)+$ ]] \
      || die 2 "--registry: use <host[:port]>/<path>, for example registry.example.org/hangar (no https://)."
  fi
  [[ $HOSTNAME_ =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$ ]] || die 2 "--hostname: not a valid host name: $HOSTNAME_"
  is_port "$HTTP_PORT" && is_port "$HTTPS_PORT" || die 2 "--http-port, --https-port: use a port number."
  is_port "$DOCKER_FIRST" && is_port "$DOCKER_LAST" && (( DOCKER_LAST >= DOCKER_FIRST && DOCKER_LAST - DOCKER_FIRST < 100 )) \
    || die 2 "--docker-ports: use a range of 1 to 100 ports, for example 18000-18019."
  [[ $DATA_DIR == /* ]] || die 2 "--data-dir: use an absolute path."
  [[ -z $OPT_VERSION ]] || is_version "$OPT_VERSION" || die 2 "--version: use X.Y.Z."
  [[ -z $OPT_TO ]] || is_version "$OPT_TO" || die 2 "--to: use X.Y.Z."
}

public_url() {
  if [[ $HTTPS_PORT == 443 ]]; then echo "https://$HOSTNAME_/"; else echo "https://$HOSTNAME_:$HTTPS_PORT/"; fi
}

installed_version() { [[ -L $OPT/current ]] && basename "$(readlink -f "$OPT/current")"; }
previous_version() { [[ -L $OPT/previous ]] && basename "$(readlink -f "$OPT/previous")"; }

# ---------------------------------------------------------------------------------------------------------------------
# Fichier des versions

VERSIONS_JSON=""
fetch_versions() {
  VERSIONS_ERROR=""
  if [[ -z $VERSIONS_URL ]]; then VERSIONS_ERROR="No address for the versions file: use --versions-url <url>."; return 1; fi
  VERSIONS_JSON=$(mktemp)
  local err
  if ! err=$(curl_get -o "$VERSIONS_JSON" "$VERSIONS_URL" 2>&1); then
    err=${err#curl: }
    VERSIONS_ERROR="Cannot read the versions file at $VERSIONS_URL: ${err:-no answer}."
    return 1
  fi
  local why
  if ! why=$(python3 -I - "$VERSIONS_JSON" <<'PY' 2>&1
import json, re, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    print("not a JSON file"); sys.exit(1)
if not isinstance(d, dict) or d.get("schemaVersion") != 1 or not isinstance(d.get("releases"), list):
    print("unknown format (schemaVersion 1 expected)"); sys.exit(1)
PY
  ); then
    VERSIONS_ERROR="Cannot read the versions file at $VERSIONS_URL: $why."
    return 1
  fi
}

# Choisit la version visée et contrôle minimumFrom. Écrit, en lignes clé=valeur :
# VERSION, POSTGRES_MAJOR, IMG_<NOM>, INSTALLER_URL, INSTALLER_SHA256 ; ou UP_TO_DATE=<installée> seul (déjà à jour) ;
# ou un refus sur la sortie d'erreur (code 1).
resolve_release() { # <installée ou vide> <visée ou vide> <registre de remplacement ou vide>
  python3 -I - "$VERSIONS_JSON" "$1" "$2" "$3" <<'PY'
import json, re, sys
path, installed, wanted, registry = sys.argv[1:5]
d = json.load(open(path, encoding="utf-8"))
V = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
key = lambda v: tuple(int(x) for x in v.split("."))
rel = {r["version"]: r for r in d["releases"]
       if isinstance(r, dict) and isinstance(r.get("version"), str) and V.match(r["version"])
       and r.get("channel", "stable") == "stable"}
def fail(msg):
    print(msg, file=sys.stderr); sys.exit(1)
if not rel:
    fail("The versions file lists no stable version.")
target = wanted or max(rel, key=key)
if installed and (target == installed or (not wanted and key(target) < key(installed))):
    # Déjà à jour : la version demandée est l'installée, ou aucune version n'est demandée et le fichier n'en a pas de plus
    # récente. Pas un refus : update le dit et s'arrête sans rien changer (code 0).
    print(f"UP_TO_DATE={installed}"); sys.exit(0)
if target not in rel:
    fail(f"Hangar {target} is not in the versions file.")
if installed:
    if key(target) < key(installed):
        fail(f"Hangar {target} is older than the installed version ({installed}).")
    mf = rel[target].get("minimumFrom")
    if isinstance(mf, str) and V.match(mf) and key(mf) > key(installed):
        # la version intermédiaire la plus haute qui accepte la version installée
        ok = [v for v, r in rel.items() if key(installed) < key(v) < key(target)
              and not (isinstance(r.get("minimumFrom"), str) and V.match(r["minimumFrom"]) and key(r["minimumFrom"]) > key(installed))]
        fail(f"Update to {max(ok, key=key) if ok else mf} first.")
r = rel[target]
imgs = r.get("images") or {}
out = {"VERSION": target}
for name in ("backend", "frontend", "postgres", "proxy"):
    i = imgs.get(name)
    if not isinstance(i, dict) or not isinstance(i.get("reference"), str) or not re.match(r"^sha256:[0-9a-f]{64}$", str(i.get("digest", ""))):
        fail(f"The versions file has no image '{name}' with a sha256 digest for {target}.")
    ref = i["reference"]
    repo = ref.rsplit(":", 1)[0] if ":" in ref.rsplit("/", 1)[-1] else ref
    if registry and name in ("backend", "frontend"):
        # --registry : ce qui précède le nom de l'image (hangar-backend…), comme image.registry du chart. PostgreSQL et
        # nginx sont les images officielles nommées par le fichier des versions, quelle que soit leur source.
        repo = registry.rstrip("/") + "/" + repo.rsplit("/", 1)[-1]
    if not re.match(r"^[A-Za-z0-9._:/-]+$", repo):
        fail(f"Invalid image reference in the versions file: {ref}")
    out["IMG_" + name.upper()] = repo + "@" + i["digest"]
    if name == "postgres":
        tag = ref.rsplit(":", 1)[1] if ":" in ref.rsplit("/", 1)[-1] else ""
        out["POSTGRES_MAJOR"] = tag.split(".")[0] if tag[:1].isdigit() else ""
inst = r.get("installer") or {}
url, sha = inst.get("url", ""), inst.get("sha256", "")
if url and not re.match(r"^https?://[^\s'\"]+$", url): fail("Invalid installer address in the versions file.")
if sha and not re.match(r"^[0-9a-f]{64}$", sha): fail("Invalid installer checksum in the versions file.")
out["INSTALLER_URL"], out["INSTALLER_SHA256"] = url, sha
for k, v in out.items():
    print(f"{k}={v}")
PY
}

# Lit la sortie de resolve_release dans des variables REL_*.
read_release() {
  local line
  REL_VERSION="" REL_POSTGRES_MAJOR="" REL_IMG_BACKEND="" REL_IMG_FRONTEND="" REL_IMG_POSTGRES="" REL_IMG_PROXY=""
  REL_INSTALLER_URL="" REL_INSTALLER_SHA256="" REL_UP_TO_DATE=""
  while IFS= read -r line; do
    case "$line" in
      UP_TO_DATE=*) REL_UP_TO_DATE=${line#*=} ;;
      VERSION=*) REL_VERSION=${line#*=} ;; POSTGRES_MAJOR=*) REL_POSTGRES_MAJOR=${line#*=} ;;
      IMG_BACKEND=*) REL_IMG_BACKEND=${line#*=} ;; IMG_FRONTEND=*) REL_IMG_FRONTEND=${line#*=} ;;
      IMG_POSTGRES=*) REL_IMG_POSTGRES=${line#*=} ;; IMG_PROXY=*) REL_IMG_PROXY=${line#*=} ;;
      INSTALLER_URL=*) REL_INSTALLER_URL=${line#*=} ;; INSTALLER_SHA256=*) REL_INSTALLER_SHA256=${line#*=} ;;
    esac
  done <<< "$1"
}

# Images de la version visée, tirées par empreinte : Docker vérifie le contenu.
# En échec : PULL_REF (la référence fautive) et PULL_ERROR (la dernière ligne de Docker), que pull_failure affiche.
pull_images() {
  local img out
  PULL_REF="" PULL_ERROR=""
  for img in "$REL_IMG_BACKEND" "$REL_IMG_FRONTEND" "$REL_IMG_POSTGRES" "$REL_IMG_PROXY"; do
    log "pull $img"
    if ! out=$(docker pull -q "$img" 2>&1); then
      printf '%s\n' "$out" >> "$LOG_FILE"
      PULL_REF=$img
      PULL_ERROR=$(grep -v '^[[:space:]]*$' <<< "$out" | tail -1 | cut -c1-300)
      return 1
    fi
    printf '%s\n' "$out" >> "$LOG_FILE"
  done
}

# Le refus d'une image : la référence fautive, la réponse de Docker et quoi faire.
pull_failure() { # <version> ; --registry ne vaut que pour les images de Hangar
  local hint=" or give the registry that holds the images with --registry <host[:port]/path>"
  [[ $PULL_REF == "$REL_IMG_POSTGRES" || $PULL_REF == "$REL_IMG_PROXY" ]] && hint=""
  printf 'Cannot download the image %s of Hangar %s: %s. Check that this machine reaches the registry and trusts its certificate%s.' \
    "$PULL_REF" "$1" "${PULL_ERROR:-no answer}" "$hint"
}

# Installeur de la version visée, contrôlé par sa somme (installer.url, installer.sha256).
fetch_installer() { # <dossier de la version>
  local dir=$1
  if [[ -n $REL_INSTALLER_URL && -n $REL_INSTALLER_SHA256 ]]; then
    curl_get -o "$dir/install.sh.tmp" "$REL_INSTALLER_URL" || { rm -f "$dir/install.sh.tmp"; return 1; }
    if [[ $(sha256sum "$dir/install.sh.tmp" | cut -d' ' -f1) != "$REL_INSTALLER_SHA256" ]]; then
      rm -f "$dir/install.sh.tmp"; return 2
    fi
    mv "$dir/install.sh.tmp" "$dir/install.sh"
  elif [[ -f ${BASH_SOURCE[0]:-} ]]; then
    cp "${BASH_SOURCE[0]}" "$dir/install.sh"
  else
    return 1
  fi
  chmod 0755 "$dir/install.sh"
}

# ---------------------------------------------------------------------------------------------------------------------
# Contrôles avant installation

OS_ID="" OS_VER="" OS_CODENAME="" ARCH=""
detect_os() {
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_ID=${ID:-unknown}; OS_VER=${VERSION_ID:-unknown}; OS_CODENAME=${VERSION_CODENAME:-}
  ARCH=$(dpkg --print-architecture 2>/dev/null || uname -m)
}

port_user() { # programme qui écoute ce port TCP, ou rien
  ss -Hltnp "sport = :$1" 2>/dev/null | head -1 | sed -n 's/.*users:(("\([^"]*\)".*/\1/p'
}

preflight_install() {
  local problems=() p
  # Déjà installé : ce seul message (ses propres ports sont occupés par lui-même).
  if [[ -L $OPT/current ]]; then
    die 1 "Hangar is already installed (version $(installed_version)). Use 'update' or 'uninstall'."
  fi
  detect_os
  local supported=0
  case "$OS_ID $OS_VER" in "debian 12"|"debian 13"|"ubuntu 22.04"|"ubuntu 24.04") supported=1 ;; esac
  [[ $ARCH == amd64 || $ARCH == arm64 ]] || supported=0
  [[ -d /run/systemd/system ]] || problems+=("systemd is not running on this machine.")
  if ((!supported)); then
    if ((OPT_FORCE)); then
      warn "Unsupported system $OS_ID $OS_VER ($ARCH): installing anyway (--force)."
    else
      problems+=("Unsupported system $OS_ID $OS_VER ($ARCH). Supported: Debian 12, 13; Ubuntu 22.04, 24.04 (amd64, arm64).")
    fi
  fi
  local cpus mem_kb
  cpus=$(nproc); mem_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
  if (( mem_kb < 1900000 )); then
    problems+=("Hangar needs at least 2 GB of memory; this machine has $((mem_kb / 1024)) MB.")
  elif (( cpus < 2 || mem_kb < 3800000 )); then
    warn "Hangar needs at least 2 CPUs and 4 GB of memory; it may be slow."
  fi
  local parent=$DATA_DIR
  while [[ ! -d $parent ]]; do parent=$(dirname "$parent"); done
  local free_kb; free_kb=$(df -Pk "$parent" | awk 'NR==2 {print $4}')
  (( free_kb >= 20 * 1024 * 1024 )) || problems+=("Hangar needs 20 GB free under $DATA_DIR; there are $((free_kb / 1024 / 1024)) GB.")
  for p in "$HTTP_PORT" "$HTTPS_PORT" $(seq "$DOCKER_FIRST" "$DOCKER_LAST"); do
    local who; who=$(port_user "$p")
    if [[ -n $who ]] || ss -Hltn "sport = :$p" 2>/dev/null | grep -q .; then
      problems+=("Port $p is already used${who:+ by $who}.")
    fi
  done
  if ((${#problems[@]})); then
    for p in "${problems[@]}"; do printf '  - %s\n' "$p" >&2; log "check: $p"; done
    die 1 "${#problems[@]} problem(s) found. Nothing was changed."
  fi
}

# Ce qui reste sur la machine quand l'installation s'arrête avant de poser Hangar (le message le dit exactement).
DOCKER_INSTALLED=""
nothing_installed() {
  if [[ -n $DOCKER_INSTALLED ]]; then
    printf 'Docker %s was installed and is kept; Hangar was not installed.' "$DOCKER_INSTALLED"
  else
    printf 'Nothing was installed.'
  fi
}

# ---------------------------------------------------------------------------------------------------------------------
# Docker (dépôt de paquets officiel de Docker)

ensure_docker() {
  if command -v docker >/dev/null 2>&1; then
    local v; v=$(docker version --format '{{.Server.Version}}' 2>/dev/null || true)
    [[ -n $v ]] || { systemctl enable --now docker >/dev/null 2>&1 || true; v=$(docker version --format '{{.Server.Version}}' 2>/dev/null || true); }
    [[ -n $v ]] || die 1 "Docker is installed but does not answer. Start it, then run the installer again."
    (( ${v%%.*} >= 24 )) || die 1 "Docker $v is too old (24 or later needed). Update it, then run the installer again."
    docker compose version >/dev/null 2>&1 || die 1 "The Docker Compose plugin (v2) is missing. Install it, then run the installer again."
    say "    Docker $v found: kept."
    if [[ -n $PROXY_ ]]; then
      warn "Make sure Docker can reach the image registry through your proxy."
    fi
    return 0
  fi
  [[ $OS_ID == debian || $OS_ID == ubuntu ]] || die 1 "Docker is missing. Install Docker 24 or later with the Compose plugin, then run the installer again."
  local apt_opts=(-q -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
  [[ -n $PROXY_ ]] && apt_opts+=(-o "Acquire::http::Proxy=$PROXY_" -o "Acquire::https::Proxy=$PROXY_")
  export DEBIAN_FRONTEND=noninteractive
  say "    Installing Docker from Docker's package repository..."
  apt-get "${apt_opts[@]}" update >> "$LOG_FILE" 2>&1
  apt-get "${apt_opts[@]}" install ca-certificates curl >> "$LOG_FILE" 2>&1
  install -d -m 0755 /etc/apt/keyrings
  curl_get -o /etc/apt/keyrings/docker.asc "https://download.docker.com/linux/$OS_ID/gpg"
  chmod a+r /etc/apt/keyrings/docker.asc
  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/%s %s stable\n' \
    "$ARCH" "$OS_ID" "$OS_CODENAME" > /etc/apt/sources.list.d/docker.list
  apt-get "${apt_opts[@]}" update >> "$LOG_FILE" 2>&1
  apt-get "${apt_opts[@]}" install docker-ce docker-ce-cli containerd.io docker-compose-plugin >> "$LOG_FILE" 2>&1
  if [[ -n $PROXY_ ]]; then
    install -d -m 0755 /etc/systemd/system/docker.service.d
    printf '[Service]\nEnvironment="HTTP_PROXY=%s" "HTTPS_PROXY=%s" "NO_PROXY=localhost,127.0.0.1"\n' "$PROXY_" "$PROXY_" \
      > /etc/systemd/system/docker.service.d/hangar-proxy.conf
    systemctl daemon-reload
  fi
  systemctl enable --now docker >> "$LOG_FILE" 2>&1
  DOCKER_INSTALLED=$(docker version --format '{{.Server.Version}}' 2>/dev/null || echo "?")
  docker compose version >/dev/null 2>&1 || die 1 "Docker was installed but 'docker compose' does not work."
  say "    Docker $DOCKER_INSTALLED installed."
}

# ---------------------------------------------------------------------------------------------------------------------
# Rendu : fichier Compose de la version, configuration du proxy, unités systemd

render_compose() { # <dossier de la version> ; lit REL_IMG_* et la configuration
  local dir=$1 proxy_env=""
  # Hangar lit le fichier des versions de cette installation (--versions-url, install.conf, sinon
  # DEFAULT_VERSIONS_URL), pas le fichier public par défaut de son image : une VM installée sur un fichier des versions
  # privé n'interroge pas le site public. « $ » doublé (Compose n'y voit pas une variable), « \\ » et « " » échappés (YAML).
  local versions_url=${VERSIONS_URL//\$/\$\$}
  versions_url=${versions_url//\\/\\\\}; versions_url=${versions_url//\"/\\\"}
  if [[ -n $PROXY_ ]]; then
    local ph pp
    ph=$(python3 -I -c 'import sys,urllib.parse as u; p=u.urlsplit(sys.argv[1]); print(p.hostname or "")' "$PROXY_")
    pp=$(python3 -I -c 'import sys,urllib.parse as u; p=u.urlsplit(sys.argv[1]); print(p.port or 80)' "$PROXY_")
    proxy_env="      HTTP_PROXY: \"$PROXY_\"
      HTTPS_PROXY: \"$PROXY_\"
      NO_PROXY: \"localhost,127.0.0.1,postgres,backend,frontend,proxy\"
      JAVA_TOOL_OPTIONS: \"-Dhttp.proxyHost=$ph -Dhttp.proxyPort=$pp -Dhttps.proxyHost=$ph -Dhttps.proxyPort=$pp -Dhttp.nonProxyHosts=localhost|127.0.0.1|postgres|backend|frontend|proxy\""
  fi
  cat > "$dir/images.env" <<EOF
IMG_BACKEND=$REL_IMG_BACKEND
IMG_FRONTEND=$REL_IMG_FRONTEND
IMG_POSTGRES=$REL_IMG_POSTGRES
IMG_PROXY=$REL_IMG_PROXY
POSTGRES_MAJOR=$REL_POSTGRES_MAJOR
EOF
  cat > "$dir/compose.yml" <<EOF
# Hangar $(basename "$dir") on this VM. Written by the Hangar installer: do not edit, it is rewritten on update.
# Secrets come from $ENV_FILE (--env-file).
name: $PROJECT

services:
  postgres:
    image: $REL_IMG_POSTGRES
    restart: unless-stopped
    environment:
      POSTGRES_DB: hangar
      POSTGRES_USER: hangar
      POSTGRES_PASSWORD: \${HANGAR_DB_PASSWORD:?}
    volumes:
      - $DATA_DIR/postgres:/var/lib/postgresql/data
    networks: [hangar]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U hangar -d hangar"]
      interval: 5s
      timeout: 3s
      retries: 30

  backend:
    image: $REL_IMG_BACKEND
    restart: unless-stopped
    stop_grace_period: 40s
    environment:
      HANGAR_DEPLOYMENT_MODE: vm
      HANGAR_PUBLIC_URL: "$(public_url)"
      HANGAR_NOEUD: $HOSTNAME_
      HANGAR_DB_URL: jdbc:postgresql://postgres:5432/hangar
      HANGAR_DB_USER: hangar
      HANGAR_DB_PASSWORD: \${HANGAR_DB_PASSWORD:?}
      HANGAR_DATA_DIR: /var/lib/hangar
      HANGAR_STORAGE_TYPE: fichier
      HANGAR_STORAGE_DIR: /var/lib/hangar/blobs
      HANGAR_SECRETS_KEY_FILE: /etc/hangar/secrets/keys.json
      HANGAR_DOCKER_PUBLISHED_PORT_FIRST: "$DOCKER_FIRST"
      HANGAR_UPDATES_DEFAULT_URL: "$versions_url"
${proxy_env}
    volumes:
      - $DATA_DIR/hangar:/var/lib/hangar
      - $KEYS_FILE:/etc/hangar/secrets/keys.json:ro
    networks: [hangar]
    depends_on:
      postgres: { condition: service_healthy }
    healthcheck:
      test: ["CMD", "bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/8080 && printf 'GET /actuator/health HTTP/1.0\\\\r\\\\nHost: localhost\\\\r\\\\n\\\\r\\\\n' >&3 && grep -q '\"UP\"' <&3"]
      interval: 10s
      timeout: 5s
      retries: 6
      start_period: ${HEALTH_TIMEOUT}s

  frontend:
    image: $REL_IMG_FRONTEND
    restart: unless-stopped
    networks: [hangar]

  proxy:
    image: $REL_IMG_PROXY
    restart: unless-stopped
    entrypoint: ["/bin/sh", "/etc/hangar-proxy/start.sh"]
    ports:
      - "$HTTP_PORT:80"
      - "$HTTPS_PORT:443"
      - "$DOCKER_FIRST-$DOCKER_LAST:$DOCKER_FIRST-$DOCKER_LAST"
    volumes:
      - $PROXY_DIR:/etc/hangar-proxy:ro
      - $DATA_DIR/hangar/tls:/etc/hangar-tls:ro
    networks: [hangar]
    healthcheck:
      test: ["CMD", "curl", "-fsS", "-o", "/dev/null", "http://127.0.0.1/_proxy/health"]
      interval: 5s
      timeout: 3s
      retries: 12

networks:
  hangar: {}
EOF
}

render_proxy() {
  install -d -m 0755 "$PROXY_DIR" "$PROXY_DIR/state"
  local redirect="https://\$host\$request_uri"
  [[ $HTTPS_PORT == 443 ]] || redirect="https://\$host:$HTTPS_PORT\$request_uri"
  local docker_listen="" p
  for p in $(seq "$DOCKER_FIRST" "$DOCKER_LAST"); do docker_listen+="    listen $p ssl;"$'\n'; done
  cat > "$PROXY_DIR/nginx.conf.tmp" <<EOF
# Hangar HTTPS proxy. Written by the Hangar installer: do not edit.
worker_processes auto;
error_log /dev/stderr warn;
pid /tmp/nginx.pid;
events { worker_connections 1024; }

http {
  access_log off;
  server_tokens off;
  # Containers are found by name at each request: the proxy keeps running while the server is replaced.
  resolver 127.0.0.11 valid=5s ipv6=off;
  client_max_body_size 0;
  proxy_http_version 1.1;
  proxy_request_buffering off;
  proxy_buffering off;
  proxy_read_timeout 600s;
  proxy_send_timeout 600s;
  proxy_connect_timeout 5s;
  proxy_set_header Host \$http_host;
  proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
  proxy_set_header X-Forwarded-Proto \$scheme;
  proxy_set_header X-Forwarded-Host \$http_host;
  proxy_set_header Connection "";
  proxy_pass_header Server;

  ssl_protocols TLSv1.2 TLSv1.3;
  ssl_certificate /etc/hangar-tls/certificate.pem;
  ssl_certificate_key /etc/hangar-tls/private-key.pem;
  ssl_session_cache shared:SSL:10m;

  map \$uri \$hangar_api {
    ~^/(api|repository|saml|oidc)(/|\$) 1;
    default 0;
  }

  server {
    listen 80;
    location = /_proxy/health { default_type text/plain; return 200 "ok\n"; }
    location / { return 308 $redirect; }
  }

  server {
    listen 443 ssl;
    http2 on;
    include /tmp/hangar-hsts.conf;
    set \$hangar_backend backend:8080;
    set \$hangar_frontend frontend:80;
    error_page 503 @maintenance;
    error_page 502 504 @unavailable;
    if (-f /etc/hangar-proxy/state/maintenance) { return 503; }

    location @maintenance {
      add_header Retry-After 30 always;
      add_header Cache-Control "no-store" always;
      if (\$hangar_api) { return 503 "Hangar is being updated. Try again in a few minutes.\n"; }
      root /etc/hangar-proxy/state;
      try_files /maintenance.html =503;
    }
    location @unavailable {
      default_type text/html;
      add_header Cache-Control "no-store" always;
      return 502 "<!doctype html><html><head><title>Hangar is not available</title></head><body><h1>Hangar is not available</h1></body></html>\n";
    }
    location /api/        { proxy_pass http://\$hangar_backend; }
    location /repository/ { proxy_pass http://\$hangar_backend; }
    location = /saml      { proxy_pass http://\$hangar_backend; }
    location /saml/       { proxy_pass http://\$hangar_backend; }
    location /oidc/       { proxy_pass http://\$hangar_backend; }
    location /            { proxy_pass http://\$hangar_frontend; }
  }

  # Docker repositories: one port per repository, everything goes to the server (X-Hangar-Port-Docker).
  server {
${docker_listen}    http2 on;
    include /tmp/hangar-hsts.conf;
    set \$hangar_backend backend:8080;
    error_page 503 @maintenance;
    error_page 502 504 @unavailable;
    if (-f /etc/hangar-proxy/state/maintenance) { return 503; }
    location @maintenance {
      add_header Retry-After 30 always;
      return 503 "Hangar is being updated. Try again in a few minutes.\n";
    }
    location @unavailable { return 502 "Hangar is not available.\n"; }
    location / {
      proxy_set_header X-Hangar-Port-Docker \$server_port;
      proxy_set_header Host \$http_host;
      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto \$scheme;
      proxy_set_header X-Forwarded-Host \$http_host;
      proxy_set_header Connection "";
      proxy_pass http://\$hangar_backend;
    }
  }
}
EOF
  mv "$PROXY_DIR/nginx.conf.tmp" "$PROXY_DIR/nginx.conf"
  cat > "$PROXY_DIR/start.sh" <<'EOF'
#!/bin/sh
# Starts nginx, then reloads it within 5 s when the certificate in /etc/hangar-tls changes. A certificate nginx refuses
# is not loaded: the one in service stays.
set -u
TLS=/etc/hangar-tls
CONF=/etc/hangar-proxy/nginx.conf
hsts() {
  if [ -f "$TLS/temporary" ]; then : > /tmp/hangar-hsts.conf
  else echo 'add_header Strict-Transport-Security "max-age=31536000" always;' > /tmp/hangar-hsts.conf; fi
}
fingerprint() { cat "$TLS/certificate.pem" "$TLS/private-key.pem" 2>/dev/null | md5sum; ls "$TLS/temporary" 2>/dev/null; md5sum "$CONF"; }
hsts
nginx -c "$CONF" -g 'daemon off;' &
pid=$!
trap 'kill -QUIT $pid 2>/dev/null; wait $pid; exit 0' TERM INT
before=$(fingerprint)
while kill -0 $pid 2>/dev/null; do
  sleep 2
  now=$(fingerprint)
  if [ "$now" != "$before" ]; then
    before=$now
    hsts
    if nginx -t -q -c "$CONF" 2>/tmp/nginx-test.log; then
      nginx -s reload -c "$CONF" && echo "hangar-proxy: configuration or certificate reloaded"
    else
      echo "hangar-proxy: new certificate or configuration refused by nginx, the previous one stays in service:" >&2
      cat /tmp/nginx-test.log >&2
    fi
  fi
done
wait $pid
EOF
}

render_maintenance() { # <de> <vers>
  cat > "$PROXY_DIR/state/maintenance.html" <<EOF
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="10">
<title>Hangar is being updated</title>
<style>
  :root { color-scheme: light dark; --bg: #f6f7f9; --fg: #1b1f24; --muted: #5b6573; --accent: #0f62fe; --card: #ffffff; }
  @media (prefers-color-scheme: dark) { :root { --bg: #14171c; --fg: #e9ecf1; --muted: #a2abb8; --accent: #78a9ff; --card: #1d2128; } }
  body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: var(--bg); color: var(--fg);
         font-family: "IBM Plex Sans", system-ui, -apple-system, "Segoe UI", sans-serif; }
  main { background: var(--card); padding: 2.5rem 3rem; border-radius: 8px; max-width: 32rem; margin: 1rem;
         box-shadow: 0 1px 3px rgba(0,0,0,.12); }
  h1 { font-size: 1.5rem; margin: 0 0 .75rem; }
  p { margin: .5rem 0; color: var(--muted); }
  .versions { color: var(--fg); font-weight: 600; }
  .bar { height: 4px; background: color-mix(in srgb, var(--accent) 20%, transparent); border-radius: 2px; overflow: hidden; margin-top: 1.5rem; }
  .bar span { display: block; height: 100%; width: 30%; background: var(--accent); animation: move 1.6s ease-in-out infinite; }
  @keyframes move { from { transform: translateX(-100%); } to { transform: translateX(340%); } }
  @media (prefers-reduced-motion: reduce) { .bar span { animation: none; width: 100%; } }
</style>
</head>
<body>
<main>
  <h1>Hangar is being updated</h1>
  <p class="versions">From $1 to $2</p>
  <p>This page refreshes by itself.</p>
  <div class="bar"><span></span></div>
</main>
</body>
</html>
EOF
}
maintenance_on() { render_maintenance "$1" "$2"; : > "$PROXY_DIR/state/maintenance"; }
maintenance_off() { rm -f "$PROXY_DIR/state/maintenance"; }

# hangar.service démarre les conteneurs (docker compose up -d) sans attendre qu'ils soient sains : un premier démarrage
# lent (machine émulée : 40 min) ne met plus le service en échec alors que Hangar finit par démarrer (essai de l’installation par un assistant).
# La santé se lit par « install.sh status » (Health: OK / STARTING / NOT OK) et par les contrôles de santé des conteneurs.

render_units() {
  cat > /etc/systemd/system/hangar.service <<EOF
[Unit]
Description=Hangar artifact repository manager
Documentation=file://$OPT/current/install.sh
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStartPre=-$OPT/bin/install.sh recover
ExecStart=/usr/bin/docker compose --project-name $PROJECT --env-file $ENV_FILE -f $OPT/current/compose.yml up -d
ExecStop=/usr/bin/docker compose --project-name $PROJECT --env-file $ENV_FILE -f $OPT/current/compose.yml down
TimeoutStartSec=900
TimeoutStopSec=180

[Install]
WantedBy=multi-user.target
EOF
  # La demande déposée par le serveur est prise par l'hôte.
  cat > /etc/systemd/system/hangar-update.path <<EOF
[Unit]
Description=Hangar update requests from the administration screens

[Path]
PathExists=$DATA_DIR/hangar/update/request.json
Unit=hangar-update.service

[Install]
WantedBy=multi-user.target
EOF
  cat > /etc/systemd/system/hangar-update.service <<EOF
[Unit]
Description=Hangar update requested from the administration screens
After=hangar.service

[Service]
Type=oneshot
ExecStart=$OPT/bin/install.sh update --from-request
TimeoutStartSec=3600
EOF
  systemctl daemon-reload
}

self_signed() { # certificat auto-signé temporaire (marqueur « temporary » lu par le serveur)
  local tls=$DATA_DIR/hangar/tls san
  install -d -m 0755 -o "$SERVER_UID" -g "$SERVER_UID" "$tls"
  if [[ $HOSTNAME_ =~ ^[0-9.]+$ ]]; then san="IP:$HOSTNAME_"; else san="DNS:$HOSTNAME_"; fi
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 30 -subj "/CN=$HOSTNAME_" \
    -addext "subjectAltName=$san" -keyout "$tls/.private-key.pem.tmp" -out "$tls/.certificate.pem.tmp" >> "$LOG_FILE" 2>&1
  chown "$SERVER_UID:$SERVER_UID" "$tls/.private-key.pem.tmp" "$tls/.certificate.pem.tmp"
  chmod 0600 "$tls/.private-key.pem.tmp"; chmod 0644 "$tls/.certificate.pem.tmp"
  mv "$tls/.private-key.pem.tmp" "$tls/private-key.pem"; mv "$tls/.certificate.pem.tmp" "$tls/certificate.pem"
  echo "Temporary self-signed certificate written by the installer." > "$tls/temporary"
  chown "$SERVER_UID:$SERVER_UID" "$tls/temporary"
}

# ---------------------------------------------------------------------------------------------------------------------
# Santé

healthy() {
  local states
  states=$(compose ps --format '{{.Service}} {{.State}} {{.Health}}' 2>/dev/null) || return 1
  local s
  for s in postgres backend frontend proxy; do
    grep -Eq "^$s running healthy$" <<< "$states" || return 1
  done
  curl -ks -o /dev/null --max-time 5 -w '%{http_code}' "https://127.0.0.1:$HTTPS_PORT/" | grep -Eq '^(200|503)$'
}

wait_healthy() { # <secondes>
  local limit=$(( $(date +%s) + $1 ))
  while (( $(date +%s) < limit )); do
    healthy && return 0
    sleep 5
  done
  return 1
}

# Le jeton est écrit par le serveur dans son journal ; lu ici, affiché seulement.
read_setup_token() {
  compose logs --no-color --no-log-prefix backend 2>/dev/null \
    | sed -n 's/.*enter the setup token: \([A-Za-z0-9_-]\{32,\}\).*/\1/p' | tail -1
}

# État du setup lu par le proxy local (GET /api/v1/setup, sans authentification) : required, finished, ou unknown.
setup_state() {
  local body
  body=$(curl -ks --max-time 5 "https://127.0.0.1:$HTTPS_PORT/api/v1/setup" 2>/dev/null) || { echo unknown; return; }
  if grep -q '"required"[[:space:]]*:[[:space:]]*true' <<< "$body"; then echo required
  elif grep -q '"required"[[:space:]]*:[[:space:]]*false' <<< "$body"; then echo finished
  else echo unknown; fi
}

# ---------------------------------------------------------------------------------------------------------------------
# État de la mise à jour (contrat admin.yaml, UpdateStatusFile)

STATUS_FROM="" STATUS_TO="" STATUS_STARTED="" STATUS_BACKUP=""
write_status() { # <état> [détail]
  local dir=$DATA_DIR/hangar/update
  [[ -d $dir ]] || install -d -m 0755 -o "$SERVER_UID" -g "$SERVER_UID" "$dir"
  python3 -I - "$dir/status.json" "$1" "${2:-}" "$OPT_REQ_ID" "$OPT_REQ_BY" "$STATUS_FROM" "$STATUS_TO" "$STATUS_STARTED" "$STATUS_BACKUP" <<'PY'
import json, os, sys, datetime
path, state, detail, rid, rby, a, b, started, backup = sys.argv[1:10]
now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
final = state in ("succeeded", "rolled-back", "failed")
d = {"id": rid or None, "fromVersion": a, "toVersion": b, "requestedBy": rby or None, "state": state,
     "detail": detail or None, "backup": backup or None, "startedAt": started or now, "updatedAt": now,
     "finishedAt": now if final else None}
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(d, f, indent=2)
os.chmod(tmp, 0o644)
os.replace(tmp, path)
PY
}

# ---------------------------------------------------------------------------------------------------------------------
# Sauvegarde

backup_now() { # <version> ; la pile tourne (au moins PostgreSQL). Écrit le dossier dans BACKUP_DIR.
  local v=$1 stamp dir size_kb free_kb
  stamp=$(date -u +%Y%m%dT%H%M%SZ)
  install -d -m 0700 "$BACKUP_ROOT"
  dir=$BACKUP_ROOT/$stamp-$v
  size_kb=$(( $(compose exec -T postgres psql -U hangar -d hangar -tAc "select pg_database_size('hangar')" 2>/dev/null || echo 0) / 1024 ))
  free_kb=$(df -Pk "$BACKUP_ROOT" | awk 'NR==2 {print $4}')
  if (( free_kb < size_kb + size_kb / 5 + 102400 )); then
    BACKUP_ERROR="not enough space in $BACKUP_ROOT ($((free_kb / 1024)) MB free, about $(( (size_kb + size_kb / 5) / 1024 + 100 )) MB needed)"
    return 1
  fi
  # Écrite à côté (.partial) puis renommée : une sauvegarde interrompue (machine arrêtée) n'est jamais prise pour bonne.
  local final=$dir; dir=$dir.partial
  ( umask 077; mkdir "$dir" )
  if ! compose exec -T postgres pg_dump -U hangar -d hangar -Fc > "$dir/database.dump" 2>> "$LOG_FILE" || [[ ! -s $dir/database.dump ]]; then
    BACKUP_ERROR="the database dump failed"
    rm -rf "$dir"; return 1
  fi
  if ! tar -C / -cf "$dir/etc-hangar.tar" "${CONF_DIR#/}" 2>> "$LOG_FILE" \
     || ! tar -C "$DATA_DIR/hangar" -cf "$dir/tls.tar" tls 2>> "$LOG_FILE" \
     || ! cp "$OPT/versions/$v/compose.yml" "$OPT/versions/$v/images.env" "$dir/" 2>> "$LOG_FILE"; then
    BACKUP_ERROR="the configuration could not be copied"
    rm -rf "$dir"; return 1
  fi
  if ! python3 -I - "$dir" "$v" <<'PY' 2>> "$LOG_FILE"
import hashlib, json, os, sys, datetime
d, v = sys.argv[1:3]
files = {}
for n in sorted(os.listdir(d)):
    p = os.path.join(d, n)
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    files[n] = {"size": os.path.getsize(p), "sha256": h.hexdigest()}
m = {"version": v, "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "files": files}
with open(os.path.join(d, "manifest.json"), "w") as f:
    json.dump(m, f, indent=2)
PY
  then
    BACKUP_ERROR="the backup manifest could not be written"
    rm -rf "$dir"; return 1
  fi
  chmod -R go-rwx "$dir"
  mv "$dir" "$final"
  BACKUP_DIR=$final
}

check_backup() { # <dossier> : sommes du manifeste
  python3 -I - "$1" <<'PY'
import hashlib, json, os, sys
d = sys.argv[1]
m = json.load(open(os.path.join(d, "manifest.json")))
for n, f in m["files"].items():
    h = hashlib.sha256()
    with open(os.path.join(d, n), "rb") as x:
        for b in iter(lambda: x.read(1 << 20), b""):
            h.update(b)
    if h.hexdigest() != f["sha256"]:
        print(f"{n}: checksum mismatch"); sys.exit(1)
PY
}

prune_backups() {
  local all=() i
  mapfile -t all < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -name '*Z-*' ! -name '*.partial' | sort -r)
  for ((i = BACKUPS_KEPT; i < ${#all[@]}; i++)); do rm -rf "${all[$i]}"; log "backup removed: ${all[$i]}"; done
}

latest_backup_of() { # <version>
  find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -name "*Z-$1" -exec test -f {}/manifest.json \; -print 2>/dev/null | sort | tail -1
}

# Restaure une sauvegarde et démarre la version qu'elle décrit.
restore_backup() { # <dossier> <version>
  local dir=$1 v=$2
  check_backup "$dir" >> "$LOG_FILE" 2>&1 || return 1
  docker compose --project-name "$PROJECT" --env-file "$ENV_FILE" -f "$OPT/current/compose.yml" stop backend frontend >> "$LOG_FILE" 2>&1 || true
  # configuration et clés de la sauvegarde
  tar -C / -xpf "$dir/etc-hangar.tar" >> "$LOG_FILE" 2>&1 || return 1
  local delai=$UPDATE_TIMEOUT   # le délai de l'opération en cours, pas celui de la configuration sauvegardée
  load_conf || return 1
  UPDATE_TIMEOUT=$delai
  rm -rf "$DATA_DIR/hangar/tls.restore"; mkdir -p "$DATA_DIR/hangar/tls.restore"
  tar -C "$DATA_DIR/hangar/tls.restore" -xpf "$dir/tls.tar" >> "$LOG_FILE" 2>&1 || return 1
  rm -rf "$DATA_DIR/hangar/tls"; mv "$DATA_DIR/hangar/tls.restore/tls" "$DATA_DIR/hangar/tls"; rmdir "$DATA_DIR/hangar/tls.restore"
  ln -sfn "versions/$v" "$OPT/current.new" && mv -T "$OPT/current.new" "$OPT/current"
  compose up -d --no-deps postgres >> "$LOG_FILE" 2>&1 || return 1
  local i
  for i in $(seq 1 60); do compose exec -T postgres pg_isready -U hangar -d postgres >/dev/null 2>&1 && break; sleep 2; done
  compose exec -T postgres psql -U hangar -d postgres -v ON_ERROR_STOP=1 -qc 'DROP DATABASE IF EXISTS hangar WITH (FORCE)' >> "$LOG_FILE" 2>&1 || return 1
  compose exec -T postgres psql -U hangar -d postgres -v ON_ERROR_STOP=1 -qc 'CREATE DATABASE hangar OWNER hangar' >> "$LOG_FILE" 2>&1 || return 1
  compose exec -T postgres pg_restore -U hangar -d hangar --exit-on-error < "$dir/database.dump" >> "$LOG_FILE" 2>&1 || return 1
  render_proxy
  compose up -d --remove-orphans >> "$LOG_FILE" 2>&1 || return 1
  wait_healthy "$UPDATE_TIMEOUT"
}

# ---------------------------------------------------------------------------------------------------------------------
# Actions

do_install() {
  need_root; open_log; lock
  local found=0
  if load_conf; then found=1; fi
  apply_options
  say "Hangar installer ($HANGAR_INSTALLER_VERSION)"
  step "Checking this machine"
  preflight_install
  step "Docker"
  ensure_docker
  step "Reading the versions file"
  fetch_versions || die 1 "$VERSIONS_ERROR $(nothing_installed)"
  local out
  out=$(resolve_release "" "$OPT_VERSION" "$REGISTRY_" 2>&1) || die 1 "$out $(nothing_installed)"
  read_release "$out"
  say "    Hangar $REL_VERSION"
  step "Downloading Hangar $REL_VERSION"
  local why
  if ! pull_images; then why="$(pull_failure "$REL_VERSION") $(nothing_installed)"; die 1 "$why"; fi

  step "Writing the configuration"
  install -d -m 0700 "$CONF_DIR"
  save_conf
  if [[ ! -f $ENV_FILE ]]; then
    ( umask 077
      printf '# Hangar secrets, written by the installer. Keep this file private.\nHANGAR_DB_PASSWORD=%s\n' \
        "$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32)" > "$ENV_FILE" )
  else
    say "    Configuration found in $CONF_DIR: kept."
  fi
  if [[ ! -f $KEYS_FILE ]]; then
    # La clé de chiffrement des secrets est créée ici, 256 bits, marquée « créée par l'installation » : l'assistant la
    # montre une fois. Un keys.json posé avant l'installation n'est pas touché (ni marqué).
    ( umask 077
      printf '{"createdBy": "installation", "active": "k1", "keys": [{"id": "k1", "key": "%s"}]}\n' "$(head -c 32 /dev/urandom | base64 | tr -d '\n')" > "$KEYS_FILE" )
  fi
  chown "$SERVER_UID:$SERVER_UID" "$KEYS_FILE"; chmod 0600 "$KEYS_FILE"; chmod 0600 "$ENV_FILE"
  install -d -m 0700 "$DATA_DIR"
  install -d -m 0700 -o 999 -g 999 "$DATA_DIR/postgres" 2>/dev/null || install -d -m 0700 "$DATA_DIR/postgres"
  install -d -m 0750 -o "$SERVER_UID" -g "$SERVER_UID" "$DATA_DIR/hangar"
  install -d -m 0750 -o "$SERVER_UID" -g "$SERVER_UID" "$DATA_DIR/hangar/blobs"
  install -d -m 0755 -o "$SERVER_UID" -g "$SERVER_UID" "$DATA_DIR/hangar/update"
  chmod 0711 "$DATA_DIR"
  [[ -f $DATA_DIR/hangar/tls/certificate.pem ]] || self_signed
  install -d -m 0700 "$BACKUP_ROOT"

  step "Installing Hangar $REL_VERSION"
  local vdir=$OPT/versions/$REL_VERSION
  install -d -m 0755 "$OPT" "$OPT/versions" "$OPT/bin" "$vdir"
  fetch_installer "$vdir" || die 1 "The installer of Hangar $REL_VERSION could not be downloaded or its checksum is wrong."
  render_compose "$vdir"
  ln -sfn "versions/$REL_VERSION" "$OPT/current"
  ln -sfn "../current/install.sh" "$OPT/bin/install.sh"
  render_proxy
  render_units
  systemctl enable hangar.service hangar-update.path >> "$LOG_FILE" 2>&1

  step "Starting Hangar (up to $HEALTH_TIMEOUT s; the first start can take several minutes. Follow it: sudo docker compose -p $PROJECT logs -f backend)"
  compose up -d >> "$LOG_FILE" 2>&1 || die 1 "Hangar is installed but could not be started. See the server log: sudo docker compose -p $PROJECT logs backend"
  systemctl start hangar.service >> "$LOG_FILE" 2>&1 &
  systemctl start hangar-update.path >> "$LOG_FILE" 2>&1
  local url; url=$(public_url)
  if ! wait_healthy "$HEALTH_TIMEOUT"; then
    # Hangar est posé et continue de démarrer (service systemd) : ce n'est ni un refus ni un retour en arrière.
    printf '%s\n' \
      "Hangar $REL_VERSION is installed but was not healthy after $HEALTH_TIMEOUT s; it keeps starting in the background." \
      "Wait a few minutes, then check:  sudo $OPT/bin/install.sh status    Follow it:  sudo docker compose -p $PROJECT logs -f backend" \
      "When it says Health: OK, open $url and get the setup token with:  sudo $OPT/bin/install.sh token" \
      "Server log: sudo docker compose -p $PROJECT logs backend    Installer log: $LOG_FILE" >&2
    log "Not healthy after $HEALTH_TIMEOUT s: installed, still starting (exit 5)"
    exit 5
  fi
  wait || true
  local token; token=$(read_setup_token)
  echo
  say "Hangar $REL_VERSION is running."
  say "Open: $url"
  if [[ -n $token ]]; then
    printf 'Setup token: %s (single use)\n' "$token"
    log "Setup token shown on the terminal (not written here)."
    if [[ -f $DATA_DIR/hangar/tls/temporary ]]; then
      say "The certificate is a temporary self-signed one: your browser will warn about it. Upload your own certificate in the setup."
    fi
  elif ((found)); then
    say "Setup was already completed."
  else
    say "The setup token is not in the server log yet: run  sudo $OPT/bin/install.sh token  in a minute."
  fi
  say "Check: sudo $OPT/bin/install.sh status"
  done_ok
}

# Demande déposée par le serveur : lue, retirée, contrôlée, puis mise à jour ordinaire.
take_request() {
  local req=$DATA_DIR/hangar/update/request.json taken
  [[ -f $req ]] || die 1 "No update request."
  taken=$(mktemp); mv "$req" "$taken"
  local parsed
  if ! parsed=$(python3 -I - "$taken" <<'PY'
import json, re, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    print("not a JSON file"); sys.exit(1)
ok = (isinstance(d, dict) and isinstance(d.get("version"), str) and re.match(r"^[0-9]+\.[0-9]+\.[0-9]+$", d["version"])
      and isinstance(d.get("id"), str) and re.match(r"^[0-9a-fA-F-]{36}$", d["id"])
      and isinstance(d.get("requestedBy"), str) and re.match(r"^[^\s\"'\\$`;|&<>]{1,128}$", d["requestedBy"]))
if not ok:
    print("invalid request"); sys.exit(1)
print(d["id"]); print(d["version"]); print(d["requestedBy"])
PY
  ); then
    rm -f "$taken"
    die 1 "Refused update request: $parsed."
  fi
  rm -f "$taken"
  { read -r OPT_REQ_ID; read -r OPT_TO; read -r OPT_REQ_BY; } <<< "$parsed"
  log "update request $OPT_REQ_ID: to $OPT_TO, by $OPT_REQ_BY"
}

# Refus sans changement, écrit aussi dans status.json (refus et raison).
refuse_update() { # <message>
  STATUS_TO=${STATUS_TO:-${OPT_TO:-unknown}}
  # Seule une demande venue de Hangar reçoit son refus dans status.json ; une commande à la main le lit sur le terminal.
  if [[ -n $OPT_REQ_ID && -n $STATUS_FROM ]]; then write_status rolled-back "$1" 2>/dev/null || true; fi
  die 1 "$1"
}

do_update() {
  need_root; open_log; lock
  load_conf || die 1 "Hangar is not installed. Use 'install'."
  apply_options
  ((OPT_FROM_REQUEST)) && take_request
  local a; a=$(installed_version) || die 1 "Hangar is not installed. Use 'install'."
  STATUS_FROM=$a; STATUS_STARTED=$(ts)
  say "Hangar installer ($HANGAR_INSTALLER_VERSION): update of Hangar $a"
  step "Reading the versions file"
  fetch_versions || refuse_update "$VERSIONS_ERROR"
  local out
  out=$(resolve_release "$a" "$OPT_TO" "$REGISTRY_" 2>&1) || refuse_update "$out"
  read_release "$out"
  if [[ -n $REL_UP_TO_DATE ]]; then
    # Pas un échec : rien à faire, rien n'est changé. Une demande venue de Hangar reçoit la réponse dans status.json.
    STATUS_TO=${OPT_TO:-$a}
    if [[ -n $OPT_REQ_ID ]]; then write_status rolled-back "Hangar $a is already up to date." 2>/dev/null || true; fi
    say "Hangar $a is already up to date."
    exit 0
  fi
  local b=$REL_VERSION; STATUS_TO=$b
  local cur_major; cur_major=$(sed -n 's/^POSTGRES_MAJOR=//p' "$OPT/current/images.env")
  if [[ -n $cur_major && -n $REL_POSTGRES_MAJOR && $cur_major != "$REL_POSTGRES_MAJOR" ]]; then
    refuse_update "This version needs PostgreSQL $REL_POSTGRES_MAJOR; see $(upgrade_guide postgresql)."
  fi
  step "Downloading Hangar $b"
  local why
  if ! pull_images; then why="$(pull_failure "$b") Nothing was changed."; refuse_update "$why"; fi
  local vdir=$OPT/versions/$b
  rm -rf "$vdir"; install -d -m 0755 "$vdir"
  if ! fetch_installer "$vdir"; then rm -rf "$vdir"; refuse_update "The installer of Hangar $b could not be downloaded or its checksum is wrong. Nothing was changed."; fi

  step "Backing up"
  write_status backing-up
  local oldprev; oldprev=$(previous_version || true)
  # Page de maintenance dès l'arrêt du serveur ; base sauvegardée serveur arrêté.
  maintenance_on "$a" "$b"
  compose stop backend >> "$LOG_FILE" 2>&1 || true
  BACKUP_ERROR="" BACKUP_DIR=""
  if ! backup_now "$a"; then
    compose up -d >> "$LOG_FILE" 2>&1 || true
    wait_healthy "$UPDATE_TIMEOUT" || true
    maintenance_off
    rm -rf "$vdir"
    write_status rolled-back "Backup failed: $BACKUP_ERROR. Nothing was changed."
    die 1 "Backup failed: $BACKUP_ERROR. Nothing was changed."
  fi
  STATUS_BACKUP=$BACKUP_DIR
  say "    Backup: $BACKUP_DIR"

  step "Updating to $b"
  write_status updating
  local reason=""
  if ! compose stop frontend >> "$LOG_FILE" 2>&1; then reason="the services could not be stopped"; fi
  if [[ -z $reason ]]; then
    # L'installeur de la version visée écrit son propre fichier Compose (render), avec la même configuration.
    if ! bash "$vdir/install.sh" render --to "$b" >> "$LOG_FILE" 2>&1 || [[ ! -s $vdir/compose.yml ]]; then
      reason="the files of version $b could not be written"
    fi
  fi
  if [[ -z $reason ]]; then
    ln -sfn "versions/$a" "$OPT/previous"
    ln -sfn "versions/$b" "$OPT/current.new" && mv -T "$OPT/current.new" "$OPT/current"
    if ! compose up -d --remove-orphans >> "$LOG_FILE" 2>&1; then reason="version $b could not be started"; fi
  fi
  if [[ -z $reason ]]; then
    step "Checking Hangar $b (up to $UPDATE_TIMEOUT s)"
    write_status checking
    wait_healthy "$UPDATE_TIMEOUT" || reason="Hangar $b did not become healthy in $UPDATE_TIMEOUT s"
  fi
  if [[ -z $reason ]]; then
    maintenance_off
    write_status succeeded "Hangar updated from $a to $b."
    prune_backups
    say "Hangar updated from $a to $b."
    done_ok
  fi

  # Retour arrière automatique.
  say "    $reason: restoring Hangar $a"
  log "rollback: $reason"
  if restore_backup "$BACKUP_DIR" "$a"; then
    maintenance_off
    if [[ -n $oldprev ]]; then ln -sfn "versions/$oldprev" "$OPT/previous"; else rm -f "$OPT/previous"; fi
    write_status rolled-back "Update to $b failed ($reason). Hangar $a was restored from the backup of $(basename "$BACKUP_DIR" | cut -d- -f1)."
    printf 'Update to %s failed (%s). Hangar %s was restored from the backup of %s.\n' "$b" "$reason" "$a" "$(basename "$BACKUP_DIR" | cut -d- -f1)"
    log "Failed: update to $b, $a restored"
    exit 3
  fi
  compose down >> "$LOG_FILE" 2>&1 || true
  maintenance_off
  write_status failed "Rollback failed. Hangar is stopped. Backup: $BACKUP_DIR."
  printf 'Rollback failed. Hangar is stopped. Backup: %s. See %s.\n' "$BACKUP_DIR" "$(upgrade_guide rollback-failed)" >&2
  log "Failed: rollback failed"
  exit 4
}

do_render() { # appelé par l'installeur précédent pendant une mise à jour : écrit compose.yml de cette version
  need_root
  load_conf || die 1 "Hangar is not installed."
  apply_options
  [[ -n $OPT_TO ]] || die 2 "render: --to is needed."
  fetch_versions || die 1 "$VERSIONS_ERROR"
  local out; out=$(resolve_release "" "$OPT_TO" "$REGISTRY_" 2>&1) || die 1 "$out"
  read_release "$out"
  render_compose "$OPT/versions/$OPT_TO"
  render_proxy
  render_units
}

do_rollback() {
  need_root; open_log; lock
  load_conf || die 1 "Hangar is not installed."
  apply_options
  local a p bdir
  a=$(installed_version) || die 1 "Hangar is not installed."
  p=$(previous_version || true)
  bdir=""; [[ -n $p ]] && bdir=$(latest_backup_of "$p")
  [[ -n $p && -n $bdir && -d $OPT/versions/$p ]] || die 1 "Nothing to roll back to."
  local when; when=$(basename "$bdir" | cut -d- -f1)
  say "Hangar $a will be replaced by Hangar $p and the backup of $when."
  say "Changes made since $when will be lost."
  confirm_hostname "Roll back to Hangar $p?"
  STATUS_FROM=$a; STATUS_TO=$p; STATUS_STARTED=$(ts); STATUS_BACKUP=$bdir
  maintenance_on "$a" "$p"
  write_status updating "Rollback to $p requested on the server."
  if restore_backup "$bdir" "$p"; then
    maintenance_off
    rm -f "$OPT/previous"
    write_status rolled-back "Hangar $p was restored from the backup of $when."
    say "Hangar $p was restored from the backup of $when."
    done_ok
  fi
  compose down >> "$LOG_FILE" 2>&1 || true
  maintenance_off
  write_status failed "Rollback failed. Hangar is stopped. Backup: $bdir."
  printf 'Rollback failed. Hangar is stopped. Backup: %s. See %s.\n' "$bdir" "$(upgrade_guide rollback-failed)" >&2
  exit 4
}

# Au démarrage de hangar.service (ExecStartPre) : une mise à jour interrompue par l'arrêt de la machine ne laisse ni la page
# de maintenance, ni un état « en cours » sans fin, ni une sauvegarde à moitié écrite. Rien à faire si un installeur tourne.
do_recover() {
  need_root
  load_conf || exit 0
  apply_options
  exec 9>>"$LOCK_FILE"
  flock -n 9 || exit 0
  maintenance_off
  find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -name '*.partial' -exec rm -rf {} + 2>/dev/null || true
  local st=$DATA_DIR/hangar/update/status.json cur
  cur=$(installed_version) || exit 0
  [[ -f $st ]] || exit 0
  python3 -I - "$st" "$cur" "$(upgrade_guide rollback)" <<'PY' || true
import json, os, sys, datetime
path, cur, guide = sys.argv[1:4]
d = json.load(open(path, encoding="utf-8"))
if d.get("state") in ("backing-up", "updating", "checking"):
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    kept = cur == d.get("fromVersion")
    d.update(state="rolled-back" if kept else "failed", updatedAt=now, finishedAt=now,
             detail=f"The update was interrupted: the machine stopped during the update. Hangar {cur} was started"
                    + (" without change." if kept else f"; check it with 'install.sh status' and see {guide}."))
    tmp = path + ".tmp"
    json.dump(d, open(tmp, "w"), indent=2); os.chmod(tmp, 0o644); os.replace(tmp, path)
PY
  exit 0
}

do_backup() {
  need_root; open_log; lock
  load_conf || die 1 "Hangar is not installed."
  apply_options
  local a; a=$(installed_version) || die 1 "Hangar is not installed."
  BACKUP_ERROR="" BACKUP_DIR=""
  backup_now "$a" || die 1 "Backup failed: $BACKUP_ERROR."
  say "Backup: $BACKUP_DIR"
  done_ok
}

# État de santé : OK (les quatre services sains et l'adresse répond), STARTING (rien en échec, au moins un service encore
# « starting » : premier démarrage, machine lente), NOT OK (un service arrêté, absent ou « unhealthy »).
health_state() {
  if healthy; then echo OK; return; fi
  local states s line
  states=$(compose ps -a --format '{{.Service}} {{.State}} {{.Health}}' 2>/dev/null) || { echo "NOT OK"; return; }
  for s in postgres backend frontend proxy; do
    line=$(grep -E "^$s " <<< "$states") || { echo "NOT OK"; return; }
    grep -Eq "^$s running (healthy|starting)?$" <<< "$line" || { echo "NOT OK"; return; }
  done
  echo STARTING
}

do_status() {
  load_conf || { say "Hangar is not installed."; exit 1; }
  apply_options
  local a; a=$(installed_version) || { say "Hangar is not installed (data kept in $DATA_DIR)."; exit 1; }
  local health svc boot
  health=$(health_state)
  svc=$(systemctl is-active hangar.service 2>/dev/null || true)
  boot=$(systemctl is-enabled hangar.service 2>/dev/null || true)
  # Un service resté en échec alors que Hangar tourne (démarrage plus long que l'attente d'une version précédente) :
  # l'état est recalculé, le service relancé (docker compose up -d ne change rien aux conteneurs qui tournent).
  if [[ $svc == failed && $health != "NOT OK" ]] && am_root; then
    systemctl reset-failed hangar.service >/dev/null 2>&1 || true
    systemctl start hangar.service >/dev/null 2>&1 || true
    svc=$(systemctl is-active hangar.service 2>/dev/null || true)
    log "status: hangar.service was failed while Hangar was running; started again ($svc)."
  fi
  echo "Hangar $a"
  echo "Address: https://$HOSTNAME_$([[ $HTTPS_PORT == 443 ]] || echo ":$HTTPS_PORT")/"
  echo "Service: ${svc:-unknown}, ${boot:-unknown} at boot"
  printf '%-10s %-10s %s\n' SERVICE STATE HEALTH
  compose ps -a --format '{{.Service}} {{.State}} {{.Health}}' 2>/dev/null | while read -r s st h; do printf '%-10s %-10s %s\n' "$s" "$st" "${h:--}"; done
  [[ -f $PROXY_DIR/state/maintenance ]] && echo "An update is running (maintenance page shown)."
  case $health in
    OK)
      echo "Health: OK"
      if [[ $(setup_state) == required ]]; then echo "Setup: not finished. Open the address above; setup token: sudo $OPT/bin/install.sh token"; fi
      exit 0 ;;
    STARTING)
      echo "Health: STARTING (Hangar is still starting; run status again in a few minutes. Follow it: sudo docker compose -p $PROJECT logs -f backend)"
      exit 1 ;;
  esac
  echo "Health: NOT OK (a service is stopped or unhealthy; server log: sudo docker compose -p $PROJECT logs backend)"
  exit 1
}

# Le jeton de setup, relu dans le journal du serveur et affiché sur le terminal seulement (jamais dans un fichier).
do_token() {
  need_root
  load_conf || die 1 "Hangar is not installed."
  apply_options
  installed_version >/dev/null || die 1 "Hangar is not installed."
  local state token
  state=$(setup_state)
  [[ $state != finished ]] || die 1 "The setup is already finished: there is no setup token any more. Sign in with the administrator account."
  token=$(read_setup_token)
  [[ -n $token ]] || die 1 "No setup token in the server log yet: Hangar is still starting. Check with: sudo $OPT/bin/install.sh status"
  echo "Open: $(public_url)"
  printf 'Setup token: %s (single use)\n' "$token"
}

do_uninstall() {
  need_root; open_log; lock
  load_conf || die 1 "Hangar is not installed."
  apply_options
  if ((OPT_PURGE)); then
    say "This deletes Hangar, its data ($DATA_DIR), its configuration ($CONF_DIR) and its backups ($BACKUP_ROOT)."
    confirm_hostname "Delete everything?"
  fi
  step "Stopping Hangar"
  if [[ -L $OPT/current ]]; then compose down --remove-orphans >> "$LOG_FILE" 2>&1 || true; fi
  systemctl disable --now hangar-update.path hangar.service >> "$LOG_FILE" 2>&1 || true
  rm -f /etc/systemd/system/hangar.service /etc/systemd/system/hangar-update.path /etc/systemd/system/hangar-update.service
  systemctl daemon-reload
  step "Removing Hangar"
  local f img
  for f in "$OPT"/versions/*/images.env; do
    [[ -f $f ]] || continue
    for img in $(sed -n 's/^IMG_[A-Z]*=//p' "$f"); do docker image rm "$img" >> "$LOG_FILE" 2>&1 || true; done
  done
  rm -rf "$OPT"
  if ((OPT_PURGE)); then
    rm -rf "$DATA_DIR" "$CONF_DIR" "$BACKUP_ROOT"
    say "Hangar, its data, configuration and backups were removed. Docker was kept."
    rm -rf "$LOG_DIR"
    echo "Done."; exit 0
  fi
  say "Data kept in $DATA_DIR, configuration in $CONF_DIR, backups in $BACKUP_ROOT."
  done_ok
}

main() {
  parse_args "$@"
  case "$ACTION" in
    help) usage; exit 0 ;;
    install) do_install ;;
    update) do_update ;;
    rollback) do_rollback ;;
    backup) do_backup ;;
    status) do_status ;;
    token) do_token ;;
    uninstall) do_uninstall ;;
    render) do_render ;;
    recover) do_recover ;;
  esac
}

# Essais (tests/installeur-vm.sh) : HANGAR_INSTALL_SOURCED=1 charge les fonctions sans rien lancer.
[[ ${HANGAR_INSTALL_SOURCED:-} == 1 ]] || main "$@"
