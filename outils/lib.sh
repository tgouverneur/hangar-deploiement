# Fonctions communes des outils Hangar. À sourcer : . "$(dirname "$0")/lib.sh"
# Règles (méthode 05-OUTILS.md § 2) : code de sortie vrai, relançable, aucun secret affiché, attente bornée.
# shellcheck shell=bash disable=SC2034

set -euo pipefail

OUTILS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOIEMENT="$(cd "$OUTILS/.." && pwd)"
# Racine de tous les dépôts (dossier de travail). Par défaut : le dossier qui contient le dépôt hangar-deploiement
# (../lots/<lot>/hangar-deploiement -> on remonte jusqu'à trouver hangar-analysis).
if [[ -z "${HANGAR_RACINE:-}" ]]; then
  HANGAR_RACINE="$(cd "$DEPLOIEMENT/.." && pwd)"
  for _r in "$HANGAR_RACINE" "$HANGAR_RACINE/.." "$HANGAR_RACINE/../.."; do
    if [[ -d "$_r/hangar-analysis" ]]; then HANGAR_RACINE="$(cd "$_r" && pwd)"; break; fi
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
