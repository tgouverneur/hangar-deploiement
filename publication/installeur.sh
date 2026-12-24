#!/usr/bin/env bash
# Étape « installeur » de la publication (RG-INSTALLATION-033, -040, -041) : vm/install.sh, marqué de sa version, de
# l'adresse par défaut du fichier des versions et de l'adresse du site (renvois au guide de mise à jour), et sa somme SHA-256.
#
#   publication/installeur.sh <X.Y.Z> --sortie <dossier> [--versions-url <url>] [--site-url <url>]
#
# Sortie : <dossier>/install.sh, <dossier>/install.sh.sha256 (« <somme>  install.sh », lisible par sha256sum -c).
# --versions-url vide (défaut) : l'installeur exige --versions-url. La publication donne
# https://hangar.espix.net/releases/versions.json (D-040 ; variable HANGAR_SITE_URL du workflow).
# --site-url : même valeur que HANGAR_SITE_URL de la construction du site ; vide (défaut) : les messages nomment la page
# « Upgrade Hangar » de la documentation au lieu de son adresse.
. "$(dirname "$0")/commun.sh"

version="${1:-}"; shift || true
est_version "$version" || echec "usage : installeur.sh <X.Y.Z> --sortie d [--versions-url u] [--site-url u]"
SORTIE=""; URL=""; SITE=""
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    --versions-url) URL="$2"; shift ;;
    --site-url) SITE="${2%/}"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -n "$SORTIE" ]] || echec "--sortie est obligatoire"
[[ -z "$URL" || "$URL" =~ ^https?://[^[:space:]\"\'\$\`\\]+$ ]] || echec "--versions-url : adresse invalide"
[[ -z "$SITE" || "$SITE" =~ ^https?://[^[:space:]\"\'\$\`\\|#?\&]+$ ]] || echec "--site-url : adresse invalide"
mkdir -p "$SORTIE"
src="$DEPLOIEMENT/vm/install.sh"
grep -q '^HANGAR_INSTALLER_VERSION="dev"$' "$src" && grep -q '^DEFAULT_VERSIONS_URL=""$' "$src" \
  && grep -q '^DEFAULT_SITE_URL=""$' "$src" \
  || echec "vm/install.sh : lignes HANGAR_INSTALLER_VERSION, DEFAULT_VERSIONS_URL ou DEFAULT_SITE_URL introuvables"
sed -e "s|^HANGAR_INSTALLER_VERSION=\"dev\"$|HANGAR_INSTALLER_VERSION=\"$version\"|" \
    -e "s|^DEFAULT_VERSIONS_URL=\"\"$|DEFAULT_VERSIONS_URL=\"$URL\"|" \
    -e "s|^DEFAULT_SITE_URL=\"\"$|DEFAULT_SITE_URL=\"$SITE\"|" "$src" > "$SORTIE/install.sh"
chmod 0755 "$SORTIE/install.sh"
bash -n "$SORTIE/install.sh" || echec "install.sh marqué : syntaxe invalide"
( cd "$SORTIE" && sha256sum install.sh > install.sh.sha256 )
ok "installeur $version : $SORTIE/install.sh ($(cut -d' ' -f1 "$SORTIE/install.sh.sha256"))"
