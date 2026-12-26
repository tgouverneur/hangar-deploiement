#!/usr/bin/env bash
# Étape « chart » du pipeline de publication (RG-INSTALLATION-033, -034 ; F-INSTALLATION-026, -027 ; X-016, D-034).
# Appelée telle quelle par le workflow GitHub Actions (.github/workflows/release.yml, par publication/chart.sh) et par l'essai local, si bien
# que les deux font la même chose.
#
#   outils/publication-chart.sh <X.Y.Z> [--registre oci://<hôte>[:port]/<chemin>] [--sortie <dossier>] [--ca-file <ca.pem>]
#                               [--images <images.json>]
#
# 0. --images (images.json de publication/images.sh, D-044) : le chart publié tire ses images par empreinte. Dans la copie
#    empaquetée seulement (chart/ n'est pas modifié) : image.backend.digest et image.frontend.digest = empreintes de
#    hangar-backend et hangar-frontend de la version, aussi écrites dans les annotations hangar/backend-digest et
#    hangar/frontend-digest de Chart.yaml (une autre étiquette donnée par l'exploitant laisse alors l'empreinte publiée de
#    côté) ; docker.relay.image = référence@empreinte de « proxy » (nginx officiel, la même que le fichier des versions,
#    D-043). Refus si images.json n'est pas celui de cette version. Sans --images : chart sans empreinte (développement).
# 1. contrôle le chart (helm lint, rendu avec des valeurs d'essai, refus attendu avec un registre d'images vidé ; avec
#    --images : rendu par empreinte, et par étiquette avec une empreinte vidée ou une autre étiquette) ;
# 2. l'empaquette : version du chart = appVersion = X.Y.Z -> <sortie>/hangar-X.Y.Z.tgz et sa somme SHA-256
#    (défaut <racine>/.publication/X.Y.Z/) ;
# 3. le pousse en OCI (helm push, RG-INSTALLATION-033) :
#    - vers un registre local (127.0.0.1 ou localhost : l'essai) : toujours, en HTTP, ou en TLS avec --ca-file (registre
#      d'essai de outils/publication-locale.sh) ;
#    - vers tout autre registre : seulement si HANGAR_PUBLIER=oui ; sinon « Publishing is disabled (D-034). » et rien
#      n'est poussé (code 0 : l'étape est coupée, pas en échec). HANGAR_PUBLIER n'est posé que par le workflow GitHub
#      (variable du dépôt, feu vert D-041), jamais sur un poste.
# Refus (code 1, rien d'écrit ni poussé) : version mal formée ; modifications non commitées sous chart/ ; version déjà
# empaquetée dans la sortie ; chart en défaut.
. "$(dirname "$0")/lib.sh"

version="${1:-}"; shift || true
REGISTRE=""; SORTIE=""; CA=""; IMAGES=""
while (($#)); do
  case "$1" in
    --images) IMAGES="${2:-}"; shift ;;
    --registre) REGISTRE="${2:-}"; shift ;;
    --sortie) SORTIE="${2:-}"; shift ;;
    --ca-file) CA="${2:-}"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || echec "usage : publication-chart.sh <X.Y.Z> [--registre oci://hôte/chemin] [--sortie dossier] [--ca-file ca.pem] [--images images.json]"
if [[ -n "$IMAGES" ]]; then
  [[ -f "$IMAGES" ]] || echec "--images : $IMAGES introuvable"
  IMAGES="$(cd "$(dirname "$IMAGES")" && pwd)/$(basename "$IMAGES")"
fi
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
if [[ -n "$IMAGES" ]]; then
  # 0. Empreintes (D-044) : valeurs et annotations de la copie, commentaires gardés.
  figer="$(python3 -I - "$IMAGES" "$version" "$travail/hangar" <<'PY'
import json, re, sys
images, version, chart = sys.argv[1:4]
d = json.load(open(images))
DG = re.compile(r"^sha256:[0-9a-f]{64}$")
def ref(nom, depot):
    i = d.get(nom) or {}
    r, dg = i.get("reference", ""), i.get("digest", "")
    if not DG.match(dg): sys.exit(f"{nom} : empreinte absente ou mal formée dans {images}")
    if depot and not re.search(rf"/{depot}:{re.escape(version)}$", r): sys.exit(f"{nom} : {r} n'est pas {depot}:{version}")
    return r, dg
(_, back), (_, front) = ref("backend", "hangar-backend"), ref("frontend", "hangar-frontend")
relais, relais_dg = ref("proxy", None)
if "@" in relais or ":" not in relais.rsplit("/", 1)[-1]: sys.exit(f"proxy : {relais} sans étiquette")
# values.yaml : chemin des clés suivi par l'indentation (fichier du chart, deux espaces par niveau).
lignes, chemin, poses = open(f"{chart}/values.yaml").read().split("\n"), [], set()
voulu = {"image.backend.digest": back, "image.frontend.digest": front, "docker.relay.image": f"{relais}@{relais_dg}"}
for n, l in enumerate(lignes):
    m = re.match(r"^( *)([A-Za-z0-9_]+):(.*)$", l)
    if not m or l.lstrip().startswith("#"): continue
    niveau = len(m.group(1)) // 2
    chemin = chemin[:niveau] + [m.group(2)]
    cle = ".".join(chemin)
    if cle in voulu:
        lignes[n] = f"{m.group(1)}{m.group(2)}: {voulu[cle]}"; poses.add(cle)
if poses != set(voulu): sys.exit(f"values.yaml : clés introuvables : {', '.join(sorted(set(voulu) - poses))}")
open(f"{chart}/values.yaml", "w").write("\n".join(lignes))
c = open(f"{chart}/Chart.yaml").read()
if not re.search(r"(?m)^annotations:$", c): sys.exit("Chart.yaml : pas de bloc annotations")
c = re.sub(r"(?m)^annotations:$", f"annotations:\n  hangar/backend-digest: \"{back}\"\n  hangar/frontend-digest: \"{front}\"", c, count=1)
open(f"{chart}/Chart.yaml", "w").write(c)
print(f"{back} {front} {relais}@{relais_dg}")
PY
  )" || echec "--images : empreintes non posées (images.json de $version attendu)"
  read -r DG_BACK DG_FRONT RELAIS <<<"$figer"
  ok "empreintes posées dans le chart empaqueté : hangar-backend ${DG_BACK:0:19}…, hangar-frontend ${DG_FRONT:0:19}…, relais $RELAIS"
fi
helm_ lint "$travail/hangar" --strict \
  --set image.registry=registry.example.org/hangar --set database.host=db.example.org --set database.existingSecret=db \
  --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org >/dev/null || echec "helm lint en défaut"
ok "helm lint"
sortie_rendu="$(helm_ template essai "$travail/hangar" --set database.host=db.example.org --set database.existingSecret=db \
  --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org --set image.registry= 2>&1 >/dev/null || true)"
grep -q "Set image.registry: the registry that holds the Hangar images." <<<"$sortie_rendu" \
  || echec "le chart se rend sans registre d'images, ou sans le message de RG-INSTALLATION-001"
ok "sans registre d'images : refusé (RG-INSTALLATION-001)"
if [[ -n "$IMAGES" ]]; then
  # Rendu du chart publié : par empreinte ; registre remplacé (miroir) : empreinte gardée ; empreinte vidée ou autre
  # étiquette : par étiquette (D-044).
  rendre() { helm_ template essai "$travail/hangar" --set database.host=db.example.org --set database.existingSecret=db \
    --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org --set docker.enabled=true "$@" | grep -E '^ +image: '; }
  vu="$(rendre)" || echec "rendu du chart publié"
  grep -qxF "          image: ghcr.io/tgouverneur/hangar/hangar-backend:$version@$DG_BACK" <<<"$vu" \
    && grep -qxF "          image: ghcr.io/tgouverneur/hangar/hangar-frontend:$version@$DG_FRONT" <<<"$vu" \
    && grep -qxF "          image: $RELAIS" <<<"$vu" || echec "chart publié : images pas figées par empreinte : $vu"
  ok "chart publié : images par étiquette et empreinte, relais nginx figé"
  vu="$(rendre --set image.registry=miroir.example.org/hangar)" || echec "rendu avec un miroir"
  grep -qxF "          image: miroir.example.org/hangar/hangar-backend:$version@$DG_BACK" <<<"$vu" || echec "miroir : empreinte perdue : $vu"
  vu="$(rendre --set image.backend.digest= --set image.frontend.digest=)" || echec "rendu sans empreinte"
  grep -qxF "          image: ghcr.io/tgouverneur/hangar/hangar-backend:$version" <<<"$vu" \
    && grep -qxF "          image: ghcr.io/tgouverneur/hangar/hangar-frontend:$version" <<<"$vu" || echec "empreinte vidée : pas tiré par étiquette : $vu"
  vu="$(rendre --set image.backend.tag=9.9.9)" || echec "rendu avec une autre étiquette"
  grep -qxF "          image: ghcr.io/tgouverneur/hangar/hangar-backend:9.9.9" <<<"$vu" || echec "autre étiquette : empreinte publiée gardée : $vu"
  ok "chart publié : miroir (empreinte gardée), empreinte vidée et autre étiquette (par étiquette)"
fi

# 2. Paquet.
helm_ package "$travail/hangar" --version "$version" --app-version "$version" -d "$travail" >/dev/null || echec "helm package en défaut"
mv "$travail/hangar-$version.tgz" "$paquet"
( cd "$SORTIE" && sha256sum "hangar-$version.tgz" > "hangar-$version.tgz.sha256" )
ok "paquet : $paquet ($(cut -c1-12 "$paquet.sha256")…)"

# 3. Envoi OCI. L'empreinte du manifeste poussé (ligne « Digest: » de helm push) est écrite dans
#    <sortie>/hangar-X.Y.Z.oci-digest : la signature et l'attestation de provenance de la CI la prennent là.
[[ -n "$REGISTRE" ]] || { info "aucun registre donné : paquet seulement"; exit 0; }
[[ "$REGISTRE" =~ ^oci://([^/]+)(/.*)?$ ]] || echec "registre mal formé : $REGISTRE (oci://hôte[:port]/chemin)"
hote="${BASH_REMATCH[1]%%:*}"
pousser() { # <options de helm push…> : pousse, montre la sortie de helm et relève l'empreinte
  local journal
  journal="$(helm_ push "$paquet" "$REGISTRE" "$@" 2>&1)" || { printf '%s\n' "$journal" >&2; return 1; }
  printf '%s\n' "$journal" >&2
  sed -n 's/^Digest: *\(sha256:[0-9a-f]\{64\}\).*$/\1/p' <<<"$journal" | head -1 > "$SORTIE/hangar-$version.oci-digest"
  [[ -s "$SORTIE/hangar-$version.oci-digest" ]] || { rm -f "$SORTIE/hangar-$version.oci-digest"; info "empreinte OCI non relevée"; }
  return 0
}
if [[ "$hote" == 127.0.0.1 || "$hote" == localhost ]]; then
  if [[ -n "$CA" ]]; then
    [[ -f "$CA" ]] || echec "certificat d'autorité introuvable : $CA"
    pousser --ca-file "$(cd "$(dirname "$CA")" && pwd)/$(basename "$CA")" \
      || echec "helm push vers le registre local en défaut"
  else
    pousser --plain-http || echec "helm push vers le registre local en défaut"
  fi
  ok "poussé vers le registre local $REGISTRE (essai)"
elif [[ "${HANGAR_PUBLIER:-}" == oui ]]; then
  pousser || echec "helm push vers $REGISTRE en défaut"
  ok "publié vers $REGISTRE"
else
  info "Publishing is disabled (D-034). Nothing was pushed to $REGISTRE."
fi
