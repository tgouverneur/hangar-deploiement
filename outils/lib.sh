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
IMG_PRISM="stoplight/prism:5.14.2"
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
