#!/usr/bin/env bash
# nexus-public (édition CORE 3.89.0-09), point de comparaison de Hangar (D-007), sur http://localhost:8081.
#
#   ./origine.sh construire     construit l'image (Maven Central et registre npm seulement ; 15 à 40 min la première fois)
#   ./origine.sh lancer         construit si besoin, lance, attend que nexus réponde
#   ./origine.sh donnees        crée les données fictives d'essai (dépôt raw, composant maven com.example)
#   ./origine.sh etat           état des conteneurs et de /service/rest/v1/status
#   ./origine.sh mot-de-passe   affiche le mot de passe admin tiré au démarrage (pour l'humain ; ne pas journaliser)
#   ./origine.sh arreter        arrête et supprime les conteneurs ; garde les données
#   ./origine.sh purger         arrête, supprime conteneurs, données et image
#
# Variables : NEXUS_PUBLIC (chemin de nexus-public, cherché dans les dossiers parents sinon),
#             ORIGINE_PORT (8081 par défaut), ORIGINE_ATTENTE (secondes, 600 par défaut).
set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE=(docker compose -f "${ICI}/compose.yaml" -p hangar-origine)
PORT="${ORIGINE_PORT:-8081}"
URL="http://localhost:${PORT}"
IMAGE="hangar-origine/nexus-core:3.89.0-09"

trouver_nexus_public() {
  if [[ -n "${NEXUS_PUBLIC:-}" ]]; then
    NEXUS_PUBLIC="$(cd "${NEXUS_PUBLIC}" && pwd)"
  else
    local d="${ICI}"
    while [[ "${d}" != "/" ]]; do
      d="$(dirname "${d}")"
      if [[ -f "${d}/nexus-public/pom.xml" ]]; then NEXUS_PUBLIC="${d}/nexus-public"; break; fi
    done
  fi
  if [[ -z "${NEXUS_PUBLIC:-}" || ! -d "${NEXUS_PUBLIC}/.git" ]]; then
    echo "nexus-public introuvable : donnez son chemin dans NEXUS_PUBLIC." >&2
    exit 2
  fi
  export NEXUS_PUBLIC
}

construire() {
  trouver_nexus_public
  echo "Construction depuis ${NEXUS_PUBLIC} (lecture seule)…"
  "${COMPOSE[@]}" build nexus
}

attendre() {
  local limite=$(( $(date +%s) + ${ORIGINE_ATTENTE:-600} ))
  printf 'Attente de %s ' "${URL}"
  until curl -fsS -o /dev/null "${URL}/service/rest/v1/status" 2>/dev/null; do
    if (( $(date +%s) > limite )); then
      echo; echo "nexus ne répond pas ; journal : docker compose -p hangar-origine logs nexus" >&2
      exit 1
    fi
    printf '.'; sleep 5
  done
  echo " prêt."
}

lancer() {
  trouver_nexus_public
  if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then construire; fi
  "${COMPOSE[@]}" up -d --no-build
  attendre
  echo "nexus-public (CORE) : ${URL}  — utilisateur admin, mot de passe : ./origine.sh mot-de-passe"
  echo "Arrêt : ./origine.sh arreter"
}

mot_de_passe() {
  # Fichier écrit par nexus au premier démarrage (AdminPasswordFileManagerImpl), supprimé quand l'admin le change.
  if [[ -n "${ORIGINE_MDP:-}" ]]; then printf '%s\n' "${ORIGINE_MDP}"; return; fi
  if ! "${COMPOSE[@]}" exec -T nexus cat /nexus-data/admin.password 2>/dev/null; then
    echo "admin.password absent (mot de passe déjà changé ?) : passez-le dans ORIGINE_MDP." >&2
    exit 1
  fi
  echo
}

api() { # api MÉTHODE CHEMIN [arguments curl…] ; identifiants passés par un fichier, jamais en argument visible
  local methode="$1" chemin="$2"; shift 2
  curl -fsS -K <(printf 'user = "admin:%s"\n' "$(mot_de_passe | tr -d '\n')") -X "${methode}" "${URL}${chemin}" "$@"
}

donnees() {
  # Données fictives seulement (PROJET.md § 4) : coordonnées com.example, contenu inventé.
  local tmp; tmp="$(mktemp -d)"; trap 'rm -rf "${tmp}"' RETURN
  if ! api GET /service/rest/v1/repositories/raw-essai -o /dev/null 2>/dev/null; then
    api POST /service/rest/v1/repositories/raw/hosted -H 'Content-Type: application/json' -d '{
      "name": "raw-essai", "online": true,
      "storage": {"blobStoreName": "default", "strictContentTypeValidation": false, "writePolicy": "ALLOW"}
    }'
    echo "dépôt raw-essai créé"
  fi
  printf 'Fichier fictif de comparaison Hangar.\n' > "${tmp}/bonjour.txt"
  api PUT /repository/raw-essai/example.org/bonjour.txt --upload-file "${tmp}/bonjour.txt"
  echo "raw-essai/example.org/bonjour.txt envoyé"

  if ! api GET /service/rest/v1/repositories/maven-essai -o /dev/null 2>/dev/null; then
    api POST /service/rest/v1/repositories/maven/hosted -H 'Content-Type: application/json' -d '{
      "name": "maven-essai", "online": true,
      "storage": {"blobStoreName": "default", "strictContentTypeValidation": true, "writePolicy": "ALLOW_ONCE"},
      "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}
    }'
    echo "dépôt maven-essai créé"
  fi
  cat > "${tmp}/demo-1.0.0.pom" <<'POM'
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>com.example</groupId>
  <artifactId>demo</artifactId>
  <version>1.0.0</version>
  <packaging>pom</packaging>
  <description>Composant fictif de comparaison Hangar</description>
</project>
POM
  if api PUT /repository/maven-essai/com/example/demo/1.0.0/demo-1.0.0.pom --upload-file "${tmp}/demo-1.0.0.pom" 2>/dev/null; then
    echo "maven-essai com.example:demo:1.0.0 envoyé"
  else
    echo "maven-essai com.example:demo:1.0.0 déjà présent (ALLOW_ONCE)"
  fi
}

etat() {
  "${COMPOSE[@]}" ps
  if curl -fsS -o /dev/null "${URL}/service/rest/v1/status" 2>/dev/null; then echo "${URL} : répond"; else echo "${URL} : ne répond pas"; fi
}

case "${1:-}" in
  construire)   construire ;;
  lancer)       lancer ;;
  donnees)      donnees ;;
  etat)         etat ;;
  mot-de-passe) mot_de_passe ;;
  arreter)      "${COMPOSE[@]}" down ;;
  purger)       "${COMPOSE[@]}" down -v --remove-orphans; docker image rm -f "${IMAGE}" >/dev/null 2>&1 || true ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
