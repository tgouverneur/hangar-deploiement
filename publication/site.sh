#!/usr/bin/env bash
# Étape « site » de la publication (RG-INSTALLATION-033, -035, -040) : construit hangar-site (Astro, dans Docker) et y
# ajoute l'installeur, sa somme et le fichier des versions de cette publication.
#
#   publication/site.sh <X.Y.Z> --sortie <dossier> --publication <dossier de la version> --versions <versions.json>
#                       [--site <dossier hangar-site>] [--frontend <dossier hangar-frontend>] [--adresse-site <url>]
#
# Sortie : <dossier>/ (site statique) avec /install.sh, /install.sh.sha256, /releases/versions.json,
# /releases/<X.Y.Z>/install.sh. Le dépôt hangar-site est copié avant la construction : la source n'est jamais modifiée.
# Sans dépôt hangar-site (lot du site pas encore livré), seuls les fichiers de l'installeur et des versions sont posés, et
# l'étape le dit. La construction voit, en lecture seule, ce dépôt et hangar-frontend (HANGAR_DEPLOIEMENT_DIR,
# HANGAR_FRONTEND_DIR : les blocs générés des guides sont refaits depuis le chart et l'installeur de cette version, et la
# construction échoue s'ils manquent : HANGAR_SITE_STRICT=1), l'installeur et le fichier des versions de cette publication
# (HANGAR_PUBLICATION_DIR) et l'adresse du site (HANGAR_SITE_URL, --adresse-site, sinon SITE_URL de l'environnement).
# Rien n'est publié ici : la mise en ligne (GitHub Pages, https://hangar.espix.net) est le job « pages » du workflow,
# seulement avec HANGAR_PUBLIER=oui (D-040).
. "$(dirname "$0")/commun.sh"

version="${1:-}"; shift || true
est_version "$version" || echec "usage : site.sh <X.Y.Z> --sortie d --publication d --versions f [--site d]"
SORTIE=""; PUB=""; VERSIONS=""; SITE="$HANGAR_RACINE/hangar-site"; FRONTEND="$HANGAR_RACINE/hangar-frontend"
ADRESSE_SITE="${SITE_URL:-}"
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    --publication) PUB="$2"; shift ;;
    --versions) VERSIONS="$2"; shift ;;
    --site) SITE="$2"; shift ;;
    --frontend) FRONTEND="$2"; shift ;;
    --adresse-site) ADRESSE_SITE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -n "$SORTIE" && -n "$PUB" && -n "$VERSIONS" ]] || echec "--sortie, --publication et --versions sont obligatoires"
[[ -f "$PUB/install.sh" && -f "$PUB/install.sh.sha256" && -f "$VERSIONS" ]] || echec "installeur ou fichier des versions absent"
rm -rf "$SORTIE"; mkdir -p "$SORTIE"
if [[ -f "$SITE/package.json" ]]; then
  [[ -f "$FRONTEND/design-system/tokens/tokens.css" ]] || echec "hangar-frontend introuvable ($FRONTEND) : le site prend son design system"
  travail="$(mktemp -d)"
  trap 'rm -rf "$travail"' EXIT
  mkdir -p "$travail/site" && git -C "$SITE" archive HEAD | tar -x -C "$travail/site"
  mkdir -p "$travail/pub"
  cp "$PUB/install.sh" "$PUB/install.sh.sha256" "$travail/pub/"
  cp "$VERSIONS" "$travail/pub/versions.json"
  # HANGAR_VERSION : les guides nomment la version publiée (chart, images), pas l'appVersion du chart du dépôt.
  env_site=(-e "HANGAR_VERSION=$version" -e HANGAR_SITE_STRICT=1 -e HANGAR_DEPLOIEMENT_DIR=/sources/hangar-deploiement
            -e HANGAR_FRONTEND_DIR=/sources/hangar-frontend -e HANGAR_PUBLICATION_DIR=/pub)
  [[ -n "$ADRESSE_SITE" ]] && env_site+=(-e "HANGAR_SITE_URL=$ADRESSE_SITE")
  info "construction de hangar-site ($(git -C "$SITE" rev-parse --short HEAD)) dans $IMG_NODE${ADRESSE_SITE:+, adresse $ADRESSE_SITE}"
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e ASTRO_TELEMETRY_DISABLED=1 "${env_site[@]}" \
    -v "$travail/site:/site" -v "$travail/pub:/pub:ro" -v "$DEPLOIEMENT:/sources/hangar-deploiement:ro" \
    -v "$FRONTEND:/sources/hangar-frontend:ro" -w /site "$IMG_NODE" \
    sh -c 'git config --global --add safe.directory "*" && npm ci --no-audit --no-fund >/dev/null && npm run build' \
    || echec "construction de hangar-site en échec"
  cp -a "$travail/site/dist/." "$SORTIE/"
else
  info "hangar-site absent ($SITE) : seuls l'installeur et le fichier des versions sont posés"
fi
# Chaque version publiée garde son installeur (adresse « installer.url » du fichier des versions) : toutes les versions
# présentes à côté de celle-ci (dossiers X.Y.Z du même parent) sont recopiées.
for d in "$(dirname "$PUB")"/*/; do
  v="$(basename "$d")"
  est_version "$v" && [[ -f "$d/install.sh" ]] || continue
  mkdir -p "$SORTIE/releases/$v"
  cp "$d/install.sh" "$d/install.sh.sha256" "$SORTIE/releases/$v/"
done
cp "$PUB/install.sh" "$PUB/install.sh.sha256" "$SORTIE/"
cp "$VERSIONS" "$SORTIE/releases/versions.json"
ok "site de $version : $SORTIE"
