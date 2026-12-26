#!/usr/bin/env bash
# Étape « chart » de la publication (RG-INSTALLATION-033) : empaquette le chart Helm (chart/hangar) à la version et le pousse
# en OCI (oci://<registre>/charts). Le chart lui-même est livré par le lot Helm (F-INSTALLATION-001 à -011) ; tant qu'il
# n'est pas dans ce dépôt, l'étape le dit et s'arrête sans erreur (le fichier des versions n'a alors pas d'entrée « chart »).
#
#   publication/chart.sh <X.Y.Z> --registre <hôte[:port]> --sortie <dossier> [--registre-public <hôte[:port]>]
#   (--registre-public : l'adresse du registre vue des clusters, écrite dans chart.json ; comme pour images.sh)
#
# Le chart publié tire ses images par empreinte (D-044) : <dossier>/images.json de l'étape « images » est exigé.
# Sortie : <dossier>/hangar-<v>.tgz et <dossier>/chart.json {"reference": "oci://<registre>/charts/hangar", "version": "<v>"}.
# Helm : celui du PATH, sinon <racine>/.outils/bin/helm (version figée du lot Helm). Registre de la boucle locale :
# --plain-http n'est pas utilisé (le registre de l'essai parle TLS) ; son certificat d'essai est passé par --ca-file.
. "$(dirname "$0")/commun.sh"

version="${1:-}"; shift || true
est_version "$version" || echec "usage : chart.sh <X.Y.Z> --registre r --sortie d [--ca-file f]"
REGISTRE=""; PUBLIC=""; SORTIE=""; CA=""
while (($#)); do
  case "$1" in
    --registre) REGISTRE="$2"; shift ;;
    --registre-public) PUBLIC="$2"; shift ;;
    --sortie) SORTIE="$2"; shift ;;
    --ca-file) CA="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -n "$REGISTRE" && -n "$SORTIE" ]] || echec "--registre et --sortie sont obligatoires"
CHART="$DEPLOIEMENT/chart/hangar"
if [[ ! -f "$CHART/Chart.yaml" ]]; then
  info "chart/hangar absent de ce dépôt (lot Helm) : étape sautée"
  exit 0
fi
# Le lot Helm livre son propre script d'empaquetage et d'envoi (outils/publication-chart.sh : lint, somme, garde D-034) :
# s'il est là, c'est lui qui fait l'étape, cette enveloppe ne fait qu'écrire chart.json pour le fichier des versions.
if [[ -x "$DEPLOIEMENT/outils/publication-chart.sh" ]]; then
  garde_publication "$REGISTRE"
  opts=(); [[ -n "$CA" ]] && opts+=(--ca-file "$CA")
  # D-044 : le chart publié tire les images de la version par empreinte (images.json de l'étape « images »).
  [[ -f "$SORTIE/images.json" ]] || echec "$SORTIE/images.json absent : l'étape « images » d'abord (D-044)"
  "$DEPLOIEMENT/outils/publication-chart.sh" "$version" --registre "oci://$REGISTRE/charts" --sortie "$SORTIE" \
    --images "$SORTIE/images.json" "${opts[@]}"
  printf '{"reference": "oci://%s/charts/hangar", "version": "%s"}\n' "${PUBLIC:-$REGISTRE}" "$version" > "$SORTIE/chart.json"
  ok "chart hangar $version (outils/publication-chart.sh)"
  exit 0
fi
HELM="$(command -v helm || echo "$HANGAR_RACINE/.outils/bin/helm")"
[[ -x "$HELM" ]] || echec "helm introuvable (PATH ou $HANGAR_RACINE/.outils/bin/helm)"
garde_publication "$REGISTRE"
mkdir -p "$SORTIE"
"$HELM" package "$CHART" --version "$version" --app-version "$version" --destination "$SORTIE" >/dev/null
opts=(); [[ -n "$CA" ]] && opts+=(--ca-file "$CA")
"$HELM" push "$SORTIE/hangar-$version.tgz" "oci://$REGISTRE/charts" "${opts[@]}" >/dev/null
printf '{"reference": "oci://%s/charts/hangar", "version": "%s"}\n' "${PUBLIC:-$REGISTRE}" "$version" > "$SORTIE/chart.json"
ok "chart hangar $version poussé dans oci://$REGISTRE/charts"
