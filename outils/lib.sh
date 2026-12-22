# Fonctions communes des outils Hangar. À sourcer : . "$(dirname "$0")/lib.sh"
# Règles (méthode 05-OUTILS.md § 2) : code de sortie vrai, relançable, aucun secret affiché, attente bornée.
# shellcheck shell=bash disable=SC2034

set -euo pipefail

OUTILS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOIEMENT="$(cd "$OUTILS/.." && pwd)"
# Racine de tous les dépôts (dossier de travail). Par défaut : le dossier qui contient le dépôt hangar-deploiement
# (../lots/<lot>/hangar-deploiement, ../lots/<étape>/<lot>/hangar-deploiement… -> on remonte, jusqu'à 5 niveaux, jusqu'à
# trouver hangar-analysis ; sinon le dossier parent). Étape 7 : à trois niveaux sous lots/, la racine n'était pas trouvée et
# installer.sh créait un nouveau fichier de clés pour une pile existante (secrets illisibles).
if [[ -z "${HANGAR_RACINE:-}" ]]; then
  HANGAR_RACINE="$(cd "$DEPLOIEMENT/.." && pwd)"
  _r="$HANGAR_RACINE"
  for _ in 1 2 3 4 5; do
    if [[ -d "$_r/hangar-analysis" ]]; then HANGAR_RACINE="$(cd "$_r" && pwd)"; break; fi
    _r="$_r/.."
  done
fi
export HANGAR_RACINE
HANGAR_GIT_BASE="${HANGAR_GIT_BASE:-ssh://git@git.espix.net:2222/civadis/hangar}"
DEPOTS_APPLICATION=(hangar-backend hangar-frontend hangar-contrats hangar-deploiement)

# Images des outils : versions figées.
IMG_ALPINE="alpine:3.21.3"
IMG_REDOCLY="redocly/cli:1.34.3"
IMG_PRISM="stoplight/prism:5.15.10"  # D-015
IMG_HURL="ghcr.io/orange-opensource/hurl:6.1.1"
IMG_PLAYWRIGHT="mcr.microsoft.com/playwright:v1.66.1-noble"
IMG_PYTHON="python:3.12-slim"
IMG_GITLEAKS="zricethezav/gitleaks:v8.24.3"
IMG_SHELLCHECK="koalaman/shellcheck:v0.10.0"
IMG_MAVEN="maven:3-eclipse-temurin-25"
IMG_NODE="node:22"
IMG_NGINX="nginx:1.28.0"
IMG_HELM="alpine/helm:3.18.4"   # même version que <racine>/.outils/bin/helm (X-012)

# Helm (chart de X-012) : <racine>/.outils/bin/helm s'il est là (version figée), sinon un helm du PATH (CI : posé à la
# même version par le workflow), sinon l'image IMG_HELM sur le réseau de l'hôte, le dossier courant monté au même chemin.
helm_() {
  if [[ -x "$HANGAR_RACINE/.outils/bin/helm" ]]; then
    "$HANGAR_RACINE/.outils/bin/helm" "$@"
  elif command -v helm >/dev/null 2>&1; then
    helm "$@"
  else
    docker run --rm --network host -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:$PWD" -w "$PWD" "$IMG_HELM" "$@"
  fi
}

info()   { printf '[%s] %s\n' "$(basename "$0" .sh)" "$*" >&2; }
ok()     { printf '[%s] OK : %s\n' "$(basename "$0" .sh)" "$*" >&2; }
erreur() { printf '[%s] ERREUR : %s\n' "$(basename "$0" .sh)" "$*" >&2; }
echec()  { erreur "$*"; exit 1; }

# Lit une variable de l'environnement, sinon de .env, sinon de .env.example (jamais affichée).
valeur_env() {
  local nom="$1" defaut="${2:-}" f v
  if [[ -n "${!nom:-}" ]]; then printf '%s' "${!nom}"; return; fi
  for f in "$DEPLOIEMENT/.env" "$DEPLOIEMENT/.env.example"; do
    if [[ -f "$f" ]] && v="$(grep -E "^${nom}=" "$f" | tail -1)" && [[ -n "$v" ]]; then
      printf '%s' "${v#*=}"; return
    fi
  done
  printf '%s' "$defaut"
}

projet()  { valeur_env HANGAR_PROJET hangar; }

# D-027 : adresse du journal du récepteur de webhooks de la pile, vue de l'hôte. HANGAR_PORT_WEBHOOKS de l'environnement
# ou de .env ; sinon HANGAR_PORT_HTTP + 10 (ce qu'installer.sh écrit dans un .env d'avant D-027).
adresse_webhooks() {
  local port="${HANGAR_PORT_WEBHOOKS:-}"
  [[ -n "$port" || ! -f "$DEPLOIEMENT/.env" ]] || port="$(grep -E '^HANGAR_PORT_WEBHOOKS=' "$DEPLOIEMENT/.env" | tail -1 | cut -d= -f2)"
  [[ -n "$port" ]] || port=$(( $(valeur_env HANGAR_PORT_HTTP 8080) + 10 ))
  printf 'http://127.0.0.1:%s' "$port"
}

# docker compose sur la pile de ce dépôt, avec .env s'il existe, sinon .env.example.
compose() {
  local envf="$DEPLOIEMENT/.env"
  [[ -f "$envf" ]] || envf="$DEPLOIEMENT/.env.example"
  docker compose --project-directory "$DEPLOIEMENT" -f "$DEPLOIEMENT/docker-compose.yml" \
    --env-file "$envf" -p "$(projet)" "$@"
}

# Attente bornée : attendre <secondes> <commande...> ; code 0 dès que la commande réussit, 1 au bout du délai.
attendre() {
  local limite=$(( $(date +%s) + $1 )); shift
  until "$@" >/dev/null 2>&1; do
    (( $(date +%s) >= limite )) && return 1
    sleep 2
  done
}

# Modules impactés (D-024, D-025) : chaque module donné, puis ceux dont la colonne « Dépend de » de
# <analyse>/modules/MODULES.md le nomme (dépendants directs : la colonne liste déjà ce dont chacun dépend). Un module par
# ligne, dans l'ordre du tableau. Code 1 : un module absent du tableau.
#   modules_impactes <dossier d'analyse> <MODULE>…
modules_impactes() {
  local analyse="$1"; shift
  [[ -f "$analyse/modules/MODULES.md" ]] || { erreur "$analyse/modules/MODULES.md introuvable"; return 1; }
  python3 -I - "$analyse/modules/MODULES.md" "$@" <<'PY'
import re, sys
chemin, demandes = sys.argv[1], sys.argv[2:]
entete, lignes = None, []
for l in open(chemin, encoding="utf-8"):
    if not l.startswith("|"):
        continue
    cellules = [c.strip() for c in l.strip().strip("|").split("|")]
    if entete is None and "Dépend de" in cellules:
        entete = cellules
    elif entete and re.fullmatch(r"[A-Z0-9]{2,12}", cellules[0]):
        lignes.append((cellules[0], set(re.findall(r"[A-Z0-9]{2,12}", cellules[entete.index("Dépend de")]))))
if not entete:
    sys.exit(f"{chemin} : colonne « Dépend de » introuvable")
connus = [m for m, _ in lignes]
absents = [m for m in demandes if m not in connus]
if absents:
    sys.exit("module(s) absent(s) de MODULES.md : " + ", ".join(absents))
for m, dependances in lignes:
    if m in demandes or dependances & set(demandes):
        print(m)
PY
}

# Empreinte de la source d'une image ([installer], D-025) : arbre du commit (HEAD, ou HEAD:<sous-dossier>), sous-modules,
# modifications non commitées et fichiers nouveaux ; sans git : toujours différente. « HEAD:. » n'existe pas pour git (le
# commit était remplacé par « sans-commit » : un commit nouveau ne reconstruisait pas l'image ; tests/installer-empreinte.sh).
empreinte() {
  local d="$1" chemin="${2:-.}" arbre="HEAD^{tree}"
  git -C "$d" rev-parse --git-dir >/dev/null 2>&1 || { date +%s%N; return; }
  [[ "$chemin" == . ]] || arbre="HEAD:$chemin"
  {
    git -C "$d" rev-parse --verify --quiet "$arbre" || echo "sans-commit"
    [[ "$chemin" != . ]] || git -C "$d" submodule status --recursive 2>/dev/null
    git -C "$d" diff HEAD --no-ext-diff --ignore-submodules=all -- "$chemin" 2>/dev/null
    git -C "$d" submodule foreach --quiet --recursive 'git diff HEAD --no-ext-diff; git ls-files -o --exclude-standard -z | xargs -0 -r sha256sum' 2>/dev/null
    (cd "$d" && git ls-files -o --exclude-standard -z -- "$chemin" | xargs -0 -r sha256sum)
  } | sha256sum | cut -c1-16
}

# Met à jour une copie d'un dépôt applicatif ([installer]) : avance rapide de main, puis ses sous-modules (le serveur
# embarque les contrats en sous-module, que git pull ne suit pas : défaut de la vague 1). Un sous-module en retard ou en
# avance n'est pas une « modification locale » : il est remis sur le commit que le dépôt désigne (sinon la copie, une
# fois décalée, n'était plus jamais mise à jour). Une vraie modification locale, ou une autre branche : rien n'est
# touché, code 2. Code 0 : à jour ; 1 : mise à jour impossible (nommée).
maj_depot() {
  local dir="$1" nom branche
  nom="$(basename "$dir")"
  branche="$(git -C "$dir" branch --show-current)"
  if [[ "$branche" != main || -n "$(git -C "$dir" status --porcelain --ignore-submodules=all)" ]]; then
    info "$nom non mis à jour (branche ${branche:-détachée}, ou modifications locales) : laissé tel quel"
    return 2
  fi
  timeout 120 git -C "$dir" pull -q --ff-only || { erreur "mise à jour de $nom impossible (git pull --ff-only)"; return 1; }
  timeout 120 git -C "$dir" submodule update -q --init --recursive \
    || { erreur "mise à jour des sous-modules de $nom impossible"; return 1; }
  info "$nom à jour ($(git -C "$dir" rev-parse --short HEAD))"
}
