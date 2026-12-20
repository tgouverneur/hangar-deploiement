#!/usr/bin/env bash
# D-023 (un seul modèle de contenu), de bout en bout, avec les vrais clients quand le poste les a : ce que déposent docker
# (docker push), npm (npm publish), pip/twine (API d'envoi historique, par curl), helm (API ChartMuseum, par curl) et mvn (PUT,
# par curl) est vu par CONTENU : arbre (Browse), recherche de l'écran et de l'API avec les critères propres au format
# (F-CONTENU-027 à -030), API du contenu, aperçu d'un nettoyage (DEPOTS) ; et un envoi par l'écran (API d'envoi) est servi sur
# /repository/. Données créées sous des noms uniques, supprimées à la fin.
#
#   preuves/exigences/D-023/clients.sh            (depuis hangar-deploiement ; pile décrite par .env)
#
# Code 0 : tout est vu ; 1 : la liste des défauts. apt n'est pas essayé : un dépôt apt exige une clé privée PGP.
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"; DEP="$(cd "$ICI/../../.." && pwd)"
val() { grep -E "^$1=" "$DEP/.env" | tail -1 | cut -d= -f2-; }
BASE="http://127.0.0.1:$(val HANGAR_PORT_HTTP)"; QUI="$(val HANGAR_DEMO_UTILISATEUR)"; MDP="$(val HANGAR_DEMO_MOT_DE_PASSE)"
PROJET="$(val HANGAR_PROJET)"; DEBUT="$(val HANGAR_PORT_DOCKER_DEBUT)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
ID="$(date +%s)$RANDOM"; defauts=()
ok() { echo "[D-023] OK : $*"; }
ko() { echo "[D-023] DÉFAUT : $*" >&2; defauts+=("$*"); }
api() { curl -s -u "$QUI:$MDP" -H 'Content-Type: application/json' "$@"; }
code() { curl -s -o /dev/null -w '%{http_code}' -u "$QUI:$MDP" "$@"; }

creer() {  # nom, corps JSON
  local c; c="$(api -o /dev/null -w '%{http_code}' -X POST "$BASE/api/v1/repositories" -d "$2")"
  [[ "$c" == 201 ]] || { ko "création du dépôt $1 : $c"; return 1; }
  for _ in $(seq 30); do [[ "$(code "$BASE/repository/$1/")" != 404 ]] && return 0; sleep 0.2; done
}
st='"storage": {"name": "default", "checkContentType": false}'
R_DOCKER="preuve-d023-docker-$ID"; R_NPM="preuve-d023-npm-$ID"; R_PYPI="preuve-d023-pypi-$ID"; R_HELM="preuve-d023-helm-$ID"
R_MVN="preuve-d023-mvn-$ID"; R_RAW="preuve-d023-raw-$ID"
creer "$R_DOCKER" "{\"name\": \"$R_DOCKER\", \"format\": \"docker\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}, \"docker\": {}}"
creer "$R_NPM" "{\"name\": \"$R_NPM\", \"format\": \"npm\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}}"
creer "$R_PYPI" "{\"name\": \"$R_PYPI\", \"format\": \"pypi\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}}"
creer "$R_HELM" "{\"name\": \"$R_HELM\", \"format\": \"helm\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}}"
creer "$R_MVN" "{\"name\": \"$R_MVN\", \"format\": \"maven2\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}, \"maven\": {\"versionPolicy\": \"RELEASE\", \"layoutPolicy\": \"STRICT\", \"contentDisposition\": \"INLINE\"}}"
creer "$R_RAW" "{\"name\": \"$R_RAW\", \"format\": \"raw\", \"kind\": \"hosted\", \"online\": true, $st, \"hosted\": {\"uploadPolicy\": \"ALLOW\"}, \"raw\": {\"contentDisposition\": \"INLINE\"}}"

# Port propre du dépôt docker (choisi par le serveur dans 18000-18099), publié par la pile à DEBUT + (port - 18000).
PORT_PILE="$(api "$BASE/api/v1/repositories/$R_DOCKER" | python3 -c 'import json,sys; print(json.load(sys.stdin)["docker"]["port"])' 2>/dev/null)"
PORT_HOTE="$(( DEBUT + ${PORT_PILE:-18000} - 18000 ))"
# --- docker : le vrai client (127.0.0.0/8 est un registre non sécurisé admis par défaut).
export DOCKER_CONFIG="$T/docker"; mkdir -p "$DOCKER_CONFIG"
IMG="127.0.0.1:$PORT_HOTE/example/preuve-d023:1.$ID"
if printf '%s' "$MDP" | docker login "127.0.0.1:$PORT_HOTE" -u "$QUI" --password-stdin >/dev/null 2>&1 \
   && docker tag alpine:3.21.3 "$IMG" && docker push -q "$IMG" >/dev/null 2>"$T/push.err"; then
  ok "docker push $IMG"
else
  ko "docker login/push vers 127.0.0.1:$PORT_HOTE : $(tail -2 "$T/push.err" 2>/dev/null)"
fi
docker rmi -f "$IMG" >/dev/null 2>&1
unset DOCKER_CONFIG

# --- npm : le vrai client.
mkdir -p "$T/npm/pkg"
cat > "$T/npm/pkg/package.json" <<EOF
{"name": "preuve-d023-$ID", "version": "1.0.0", "description": "Preuve D-023 $ID", "author": "Preuve Example <preuve@example.org>",
 "license": "Apache-2.0", "keywords": ["preuve-d023-$ID"], "main": "index.js"}
EOF
echo "module.exports = 1;" > "$T/npm/pkg/index.js"
reg="${BASE#http:}/repository/$R_NPM/"
printf '%s\n' "registry=$BASE/repository/$R_NPM/" "$reg:_auth=$(printf '%s:%s' "$QUI" "$MDP" | base64 -w0)" > "$T/npm/.npmrc"
if (cd "$T/npm/pkg" && npm publish --userconfig "$T/npm/.npmrc" --cache "$T/npm/cache" >"$T/npm.log" 2>&1); then
  ok "npm publish preuve-d023-$ID"
else
  ko "npm publish : $(tail -3 "$T/npm.log")"
fi

# --- pypi (API d'envoi de twine), helm (ChartMuseum), maven (PUT de mvn deploy) : par curl.
printf 'roue-%s' "$ID" > "$T/preuve_d023-1.0-py3-none-any.whl"
c="$(curl -s -o "$T/pypi.out" -w '%{http_code}' -u "$QUI:$MDP" -F ':action=file_upload' -F protocol_version=1 \
  -F "name=preuve-d023-$ID" -F version=1.0 -F metadata_version=2.1 -F filetype=bdist_wheel -F pyversion=py3 \
  -F "summary=Resume preuve $ID" -F "keywords=preuve-d023-$ID" \
  -F "sha256_digest=$(sha256sum "$T/preuve_d023-1.0-py3-none-any.whl" | cut -d' ' -f1)" \
  -F "content=@$T/preuve_d023-1.0-py3-none-any.whl;type=application/octet-stream" "$BASE/repository/$R_PYPI/")"
[[ "$c" == 200 ]] && ok "envoi pypi" || ko "envoi pypi : $c $(head -c 200 "$T/pypi.out")"

mkdir -p "$T/chart/preuve-d023"
printf 'apiVersion: v2\nname: preuve-d023\nversion: 0.1.%s\ndescription: Preuve D-023\n' "$ID" > "$T/chart/preuve-d023/Chart.yaml"
tar -C "$T/chart" -czf "$T/chart.tgz" preuve-d023
c="$(curl -s -o "$T/helm.out" -w '%{http_code}' -u "$QUI:$MDP" -H 'Content-Type: application/octet-stream' \
  --data-binary "@$T/chart.tgz" "$BASE/repository/$R_HELM/api/charts")"
[[ "$c" == 201 ]] && ok "envoi helm (ChartMuseum)" || ko "envoi helm : $c $(head -c 200 "$T/helm.out")"

g=com/example/preuve-d023/1.0
printf '<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve-d023</artifactId><version>1.0</version></project>' > "$T/p.pom"
printf 'PK\003\004preuve' > "$T/p.jar"
for f in pom jar; do
  c="$(code -T "$T/p.$f" "$BASE/repository/$R_MVN/$g/preuve-d023-1.0.$f")"; [[ "$c" == 201 ]] || ko "PUT maven .$f : $c"
done

# --- envoi par l'écran (API d'envoi de CONTENU), servi sur /repository/.
printf 'ecran-%s' "$ID" > "$T/ecran.txt"
c="$(curl -s -o /dev/null -w '%{http_code}' -u "$QUI:$MDP" -F 'raw.directory=docs' -F "raw.asset1=@$T/ecran.txt;type=text/plain" \
  -F 'raw.asset1.filename=ecran.txt' "$BASE/api/v1/components?repository=$R_RAW")"
[[ "$c" == 201 ]] || ko "envoi par l'écran : $c"
[[ "$(curl -s -u "$QUI:$MDP" "$BASE/repository/$R_RAW/docs/ecran.txt")" == "ecran-$ID" ]] \
  && ok "envoi de l'écran servi sur /repository/" || ko "envoi de l'écran non servi sur /repository/$R_RAW/docs/ecran.txt"

# --- Ce que CONTENU en voit.
attendre_composant() {  # dépôt, format ; rend le JSON de l'API du contenu
  local r
  for _ in $(seq 50); do
    r="$(api "$BASE/api/v1/components?repository=$1")"
    [[ "$r" == *"\"format\":\"$2\""* ]] && { printf '%s' "$r"; return 0; }
    sleep 0.2
  done
  printf '%s' "$r"; return 1
}
voir() {  # libellé, dépôt, format, critères de recherche (query string), texte attendu dans l'arbre
  local lib="$1" d="$2" f="$3" q="$4" racine
  if attendre_composant "$d" "$f" >"$T/c.json"; then ok "$lib : API du contenu ($(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["items"]))' "$T/c.json") composant(s))"
  else ko "$lib : absent de l'API du contenu ($(head -c 200 "$T/c.json"))"; fi
  racine="$(api "$BASE/api/v1/browse/repositories/$d/tree?path=%2F")"
  [[ "$racine" == *"\"items\":[{"* ]] && ok "$lib : arbre (Browse)" || ko "$lib : arbre vide ($(head -c 200 <<<"$racine"))"
  local s; s="$(api "$BASE/api/v1/search/components?repository=$d&format=$f&$q")"
  [[ "$s" == *"\"repository\":\"$d\""* ]] && ok "$lib : recherche de l'API ($q)" || ko "$lib : recherche de l'API ($q) : $(head -c 200 <<<"$s")"
  s="$(api "$BASE/api/v1/ui/search/components?repository=$d&format=$f&$q")"
  [[ "$s" == *"\"repository\":\"$d\""* ]] && ok "$lib : recherche de l'écran ($q)" || ko "$lib : recherche de l'écran ($q) : $(head -c 200 <<<"$s")"
  # Nettoyage : seuls les critères de date valent pour tous les formats ; les fichiers du dépôt d'essai sont vieillis de
  # deux jours dans la base de la pile, puis l'aperçu « publié il y a plus d'un jour » doit les trouver.
  docker exec "$PROJET-postgres-1" psql -q -U "$(val HANGAR_DB_USER)" -d "$(val HANGAR_DB_NAME)" -c \
    "update contenu_fichier set cree_le = cree_le - interval '2 days', blob_cree_le = blob_cree_le - interval '2 days' where depot = '$d'" >/dev/null
  s="$(api -X POST "$BASE/api/v1/cleanup-previews" -d "{\"policyName\": \"preuve-$ID\", \"repository\": \"$d\", \"format\": \"$f\", \"criteria\": {\"publishedMoreThanDays\": 1}}")"
  [[ "$s" == *'"total":'* && "$s" != *'"total":0'* ]] && ok "$lib : aperçu de nettoyage" || ko "$lib : aperçu de nettoyage : $(head -c 200 <<<"$s")"
}
voir docker "$R_DOCKER" docker "docker.imageName=example/preuve-d023&docker.imageTag=1.$ID"
voir npm "$R_NPM" npm "npm.keywords=preuve-d023-$ID&npm.license=Apache-2.0"
voir pypi "$R_PYPI" pypi "pypi.summary=Resume%20preuve%20$ID"
voir helm "$R_HELM" helm "name=preuve-d023"
voir maven "$R_MVN" maven2 "maven.artifactId=preuve-d023&maven.groupId=com.example"
voir raw-ecran "$R_RAW" raw "name=docs/ecran.txt"

for d in "$R_DOCKER" "$R_NPM" "$R_PYPI" "$R_HELM" "$R_MVN" "$R_RAW"; do
  api -o /dev/null -X DELETE -H "X-XSRF-TOKEN: x" "$BASE/api/v1/repositories/$d"
done
if ((${#defauts[@]})); then echo "[D-023] ${#defauts[@]} défaut(s)" >&2; exit 1; fi
echo "[D-023] OK : docker, npm, pypi, helm, maven et l'envoi de l'écran sont un seul contenu"
