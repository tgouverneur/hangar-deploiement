#!/usr/bin/env bash
# Étape « chart » du pipeline de publication (RG-INSTALLATION-033, -034 ; F-INSTALLATION-026, -027 ; X-016, D-034).
# Appelée telle quelle par le workflow GitHub Actions (.github/workflows/release.yml, par publication/chart.sh) et par l'essai local, si bien
# que les deux font la même chose.
#
#   outils/publication-chart.sh <X.Y.Z> [--registre oci://<hôte>[:port]/<chemin>] [--sortie <dossier>] [--ca-file <ca.pem>]
#
# 1. contrôle le chart (helm lint, rendu avec des valeurs d'essai, refus attendu sans registre d'images) ;
# 2. l'empaquette : version du chart = appVersion = X.Y.Z -> <sortie>/hangar-X.Y.Z.tgz et sa somme SHA-256
#    (défaut <racine>/.publication/X.Y.Z/) ;
# 3. le pousse en OCI (helm push, RG-INSTALLATION-033) :
#    - vers un registre local (127.0.0.1 ou localhost : l'essai) : toujours, en HTTP, ou en TLS avec --ca-file (registre
#      d'essai de outils/publication-locale.sh) ;
#    - vers tout autre registre : seulement si HANGAR_PUBLIER=oui ; sinon « Publishing is disabled (D-034). » et rien
#      n'est poussé (code 0 : l'étape est coupée, pas en échec). Tant que le commanditaire n'a pas donné son feu vert,
#      HANGAR_PUBLIER n'est posé nulle part.
# Refus (code 1, rien d'écrit ni poussé) : version mal formée ; modifications non commitées sous chart/ ; version déjà
# empaquetée dans la sortie ; chart en défaut.
. "$(dirname "$0")/lib.sh"

version="${1:-}"; shift || true
REGISTRE=""; SORTIE=""; CA=""
while (($#)); do
  case "$1" in
    --registre) REGISTRE="${2:-}"; shift ;;
    --sortie) SORTIE="${2:-}"; shift ;;
    --ca-file) CA="${2:-}"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || echec "usage : publication-chart.sh <X.Y.Z> [--registre oci://hôte/chemin] [--sortie dossier] [--ca-file ca.pem]"
CHART="$DEPLOIEMENT/chart/hangar"
[[ -f "$CHART/Chart.yaml" ]] || echec "chart introuvable : $CHART"
if [[ -n "$(git -C "$DEPLOIEMENT" status --porcelain -- chart/)" ]]; then
  echec "modifications non commitées sous chart/ : le chart publié doit être celui d'un commit. Rien n'est empaqueté"
fi
SORTIE="${SORTIE:-$HANGAR_RACINE/.publication/$version}"
mkdir -p "$SORTIE"
SORTIE="$(cd "$SORTIE" && pwd)"
paquet="$SORTIE/hangar-$version.tgz"

[[ ! -e "$paquet" ]] || echec "la version $version est déjà empaquetée ($paquet) : une version publiée ne change jamais"

# Le conteneur helm (sans helm local) ne voit que le dossier courant : la racine contient le chart et la sortie.
if [[ ! -x "$HANGAR_RACINE/.outils/bin/helm" ]] && ! command -v helm >/dev/null 2>&1; then
  case "$SORTIE/" in "$HANGAR_RACINE"/*) ;; *) echec "sortie hors de $HANGAR_RACINE : invisible du conteneur helm" ;; esac
fi
cd "$HANGAR_RACINE" || exit 1

# 1. Contrôles.
travail="$(mktemp -d "$SORTIE/.chart-XXXXXX")"
trap 'rm -rf "$travail"' EXIT
cp -r "$CHART" "$travail/hangar"
sed -i -E "s/^version: .*/version: $version/; s/^appVersion: .*/appVersion: \"$version\"/" "$travail/hangar/Chart.yaml"
helm_ lint "$travail/hangar" --strict \
  --set image.registry=registry.example.org/hangar --set database.host=db.example.org --set database.existingSecret=db \
  --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org >/dev/null || echec "helm lint en défaut"
ok "helm lint"
sortie_rendu="$(helm_ template essai "$travail/hangar" --set database.host=db.example.org --set database.existingSecret=db \
  --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org 2>&1 >/dev/null || true)"
grep -q "Set image.registry: no public registry is configured yet." <<<"$sortie_rendu" \
  || echec "le chart se rend sans registre d'images, ou sans le message de RG-INSTALLATION-001"
ok "sans registre d'images : refusé (RG-INSTALLATION-001)"

# 2. Paquet.
helm_ package "$travail/hangar" --version "$version" --app-version "$version" -d "$travail" >/dev/null || echec "helm package en défaut"
mv "$travail/hangar-$version.tgz" "$paquet"
( cd "$SORTIE" && sha256sum "hangar-$version.tgz" > "hangar-$version.tgz.sha256" )
ok "paquet : $paquet ($(cut -c1-12 "$paquet.sha256")…)"

# 3. Envoi OCI.
[[ -n "$REGISTRE" ]] || { info "aucun registre donné : paquet seulement"; exit 0; }
[[ "$REGISTRE" =~ ^oci://([^/]+)(/.*)?$ ]] || echec "registre mal formé : $REGISTRE (oci://hôte[:port]/chemin)"
hote="${BASH_REMATCH[1]%%:*}"
if [[ "$hote" == 127.0.0.1 || "$hote" == localhost ]]; then
  if [[ -n "$CA" ]]; then
    [[ -f "$CA" ]] || echec "certificat d'autorité introuvable : $CA"
    helm_ push "$paquet" "$REGISTRE" --ca-file "$(cd "$(dirname "$CA")" && pwd)/$(basename "$CA")" \
      || echec "helm push vers le registre local en défaut"
  else
    helm_ push "$paquet" "$REGISTRE" --plain-http || echec "helm push vers le registre local en défaut"
  fi
  ok "poussé vers le registre local $REGISTRE (essai)"
elif [[ "${HANGAR_PUBLIER:-}" == oui ]]; then
  helm_ push "$paquet" "$REGISTRE" || echec "helm push vers $REGISTRE en défaut"
  ok "publié vers $REGISTRE"
else
  info "Publishing is disabled (D-034). Nothing was pushed to $REGISTRE."
fi
