#!/usr/bin/env bash
# Étape « site » de la publication (RG-INSTALLATION-033, -035, -040) : construit hangar-site (Astro, dans Docker) et y
# ajoute l'installeur, sa somme et le fichier des versions de cette publication.
#
#   publication/site.sh <X.Y.Z> --sortie <dossier> --publication <dossier de la version> --versions <versions.json>
#                       [--site <dossier hangar-site>]
#
# Sortie : <dossier>/ (site statique) avec /install.sh, /install.sh.sha256, /releases/versions.json,
# /releases/<X.Y.Z>/install.sh. Le dépôt hangar-site est copié avant la construction : la source n'est jamais modifiée.
# Sans dépôt hangar-site (lot du site pas encore livré), seuls les fichiers de l'installeur et des versions sont posés, et
# l'étape le dit. Rien n'est publié ici : la mise en ligne (Pages) est une étape du workflow, coupée (D-034).
. "$(dirname "$0")/commun.sh"

version="${1:-}"; shift || true
est_version "$version" || echec "usage : site.sh <X.Y.Z> --sortie d --publication d --versions f [--site d]"
SORTIE=""; PUB=""; VERSIONS=""; SITE="$HANGAR_RACINE/hangar-site"
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    --publication) PUB="$2"; shift ;;
    --versions) VERSIONS="$2"; shift ;;
    --site) SITE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -n "$SORTIE" && -n "$PUB" && -n "$VERSIONS" ]] || echec "--sortie, --publication et --versions sont obligatoires"
[[ -f "$PUB/install.sh" && -f "$PUB/install.sh.sha256" && -f "$VERSIONS" ]] || echec "installeur ou fichier des versions absent"
rm -rf "$SORTIE"; mkdir -p "$SORTIE"
if [[ -f "$SITE/package.json" ]]; then
  travail="$(mktemp -d)"
  trap 'rm -rf "$travail"' EXIT
  git -C "$SITE" archive HEAD | tar -x -C "$travail"
  info "construction de hangar-site ($(git -C "$SITE" rev-parse --short HEAD)) dans $IMG_NODE"
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e ASTRO_TELEMETRY_DISABLED=1 -v "$travail:/site" -w /site "$IMG_NODE" \
    sh -c 'npm ci --no-audit --no-fund >/dev/null && npm run build >/dev/null' || echec "construction de hangar-site en échec"
  cp -a "$travail/dist/." "$SORTIE/"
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
