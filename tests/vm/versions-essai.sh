#!/usr/bin/env bash
# Versions d'essai de la mise à jour VM (spec INSTALLATION § 8 ; R-I-11, R-I-12) : à partir d'une version N publiée par
# l'essai local du pipeline (outils/publication-locale.sh N), fabrique et ajoute au fichier des versions de l'essai :
#   N+1 : le serveur de N plus une migration d'essai sans effet visible (table essai_maj_n1) ;
#   N+2 : N+1 plus une seconde migration (table essai_maj_n2), dont le serveur ne devient JAMAIS sain (sa santé est
#         déplacée sur un autre port : /actuator/health répond 404 sur 8080). Essai seulement : jamais publiée.
#
#   tests/vm/versions-essai.sh <N> <N+1> <N+2> [--sortie d] [--adresse-site url] [--site d]
#   (--site : le dépôt hangar-site dont le site est reconstruit, comme publication-locale.sh --site)
#
# Les mêmes étapes que la publication (installeur.sh, fichier-versions.sh, site.sh) ; seules les images du serveur sont
# dérivées de celle de N au lieu d'être reconstruites. Registre et site de l'essai local (127.0.0.1:5000, :5443).
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
. "$ICI/../../publication/commun.sh"

N="${1:-}"; N1="${2:-}"; N2="${3:-}"; shift 3 || true
SORTIE="$HANGAR_RACINE/.publication"; ADRESSE_SITE="https://127.0.0.1:5443"; SITE_DEPOT=""
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    --adresse-site) ADRESSE_SITE="$2"; shift ;;
    --site) SITE_DEPOT="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
est_version "$N" && est_version "$N1" && est_version "$N2" || echec "usage : versions-essai.sh <N> <N+1> <N+2>"
[[ -f "$SORTIE/$N/images.json" ]] || echec "$N n'a pas été publiée par l'essai local ($SORTIE/$N/images.json)"
REG="127.0.0.1:5000"
# Adresse du registre écrite dans le fichier des versions : celle de N (publication-locale.sh --adresse-registre).
lire_ref() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["backend"]["reference"])' "$1"; }
PUB="$(lire_ref "$SORTIE/$N/images.json")"; PUB="${PUB%/hangar/hangar-backend:*}"

lire() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]][sys.argv[3]])' "$@"; }

fabriquer() { # <version> <migrations…> [--jamais-sain]
  local v="$1"; shift
  local jamais=0 migr=()
  for a in "$@"; do if [[ "$a" == --jamais-sain ]]; then jamais=1; else migr+=("$a"); fi; done
  local D="$SORTIE/$v" ctx; ctx="$(mktemp -d)"
  rm -rf "$D"; mkdir -p "$D" "$ctx/migrations"
  local base; base="$REG/hangar/hangar-backend@$(lire "$SORTIE/$N/images.json" backend digest)"
  for m in "${migr[@]}"; do
    local num="${m%%:*}" table="${m#*:}"
    printf -- '-- Migration d%sessai (tests/vm/versions-essai.sh) : sans effet visible.\ncreate table %s (version text not null);\ninsert into %s values (%s);\n' \
      "'" "$table" "$table" "'$v'" > "$ctx/migrations/V${num}__${table}.sql"
  done
  {
    echo "FROM $base"
    echo "COPY --chown=10001:10001 migrations /opt/hangar/migrations-essai"
    echo "ENV SPRING_FLYWAY_LOCATIONS=classpath:db/migration,filesystem:/opt/hangar/migrations-essai"
    ((jamais)) && echo "ENV MANAGEMENT_SERVER_PORT=9999"
    echo "LABEL org.opencontainers.image.version=$v"
  } > "$ctx/Dockerfile"
  local ref="$REG/hangar/hangar-backend:$v"
  docker build -q -t "$ref" "$ctx" >/dev/null
  docker push -q "$ref" >/dev/null
  local dig; dig="$(docker image inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$ref" | grep -F "$REG/hangar/hangar-backend@" | head -1 | cut -d@ -f2)"
  # écrans : ceux de N, réétiquetés pour cette version (même empreinte) ; PostgreSQL et proxy : les références de Docker
  # Hub de N, reprises telles quelles (D-043)
  local fr="$REG/hangar/hangar-frontend:$v"
  docker pull -q "$REG/hangar/hangar-frontend@$(lire "$SORTIE/$N/images.json" frontend digest)" >/dev/null
  docker tag "$REG/hangar/hangar-frontend@$(lire "$SORTIE/$N/images.json" frontend digest)" "$fr"
  docker push -q "$fr" >/dev/null
  python3 -I - "$SORTIE/$N/images.json" "$D/images.json" "$PUB${ref#"$REG"}" "$dig" "$PUB${fr#"$REG"}" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
d["backend"] = {"reference": sys.argv[3], "digest": sys.argv[4]}
d["frontend"]["reference"] = sys.argv[5]
json.dump(d, open(sys.argv[2], "w"), indent=2)
PY
  "$PUBLICATION/installeur.sh" "$v" --sortie "$D" --versions-url "$ADRESSE_SITE/releases/versions.json" \
    --site-url "$ADRESSE_SITE"
  "$PUBLICATION/fichier-versions.sh" ajouter --fichier "$SORTIE/versions.json" --version "$v" --images "$D/images.json" \
    --installeur-url "$ADRESSE_SITE/releases/$v/install.sh" --installeur-sha256 "$(cut -d' ' -f1 "$D/install.sh.sha256")" \
    --notes "$ADRESSE_SITE/releases/$v" --minimum-from "$N"
  rm -rf "$ctx"
  ok "$v : serveur $dig$( ((jamais)) && echo ' (jamais sain, essai seulement)')"
}

fabriquer "$N1" 9000:essai_maj_n1
fabriquer "$N2" 9000:essai_maj_n1 9001:essai_maj_n2 --jamais-sain
"$PUBLICATION/site.sh" "$N2" --sortie "$SORTIE/site" --publication "$SORTIE/$N2" --versions "$SORTIE/versions.json" \
  --adresse-site "$ADRESSE_SITE" ${SITE_DEPOT:+--site "$SITE_DEPOT"}
