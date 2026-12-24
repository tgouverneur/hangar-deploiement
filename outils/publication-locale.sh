#!/usr/bin/env bash
# [publication-locale] Essai local du pipeline de publication (RG-INSTALLATION-034, F-INSTALLATION-027) : les mêmes étapes
# que le workflow (publication/*.sh), contre un registre local et un dossier de sortie ; rien n'est publié (D-034).
#
#   outils/publication-locale.sh <X.Y.Z> [--backend d] [--frontend d] [--site d] [--sortie d] [--minimum-from X.Y.Z]
#                                [--adresse-site https://10.0.2.2:5443]   (adresse du site vue des clients ; défaut 127.0.0.1)
#                                [--adresse-registre 10.0.2.2:5000]       (adresse du registre vue des clients ; défaut : l'hôte
#                                                                          de --adresse-site, port 5000)
#   outils/publication-locale.sh servir   [--sortie d]     sert le site construit en HTTPS sur 127.0.0.1:5443, et relance le
#                                                          registre local s'il est arrêté (images gardées dans son volume)
#   outils/publication-locale.sh arreter  [--sortie d]     arrête le registre et le site locaux (les fichiers restent)
#
# Sortie (défaut <racine>/.publication) : <X.Y.Z>/ (images.json, chart, install.sh et sa somme), versions.json (le fichier
# des versions de l'essai, une entrée par version), site/ (le site construit), tls/ (autorité et certificat d'essai du
# registre et du site, pour 127.0.0.1, localhost et 10.0.2.2, l'hôte vu d'une VM qemu).
# Registre local : conteneur hangar-publication-registre (registry:2.8.3), 127.0.0.1:5000, TLS. Les images y sont poussées
# par 127.0.0.1:5000, mais le fichier des versions et chart.json portent l'adresse du registre vue des clients
# (--adresse-registre : une VM qemu voit l'hôte en 10.0.2.2) : la cible les tire sans --registry. Une adresse qui est une IP
# de ce poste (autre que la boucle locale) est aussi écoutée, par le registre et le site ; le certificat d'essai couvre les
# adresses données.
# Refus (code 1, rien n'est construit) : un dépôt (hangar-deploiement, backend, frontend, site) avec des modifications non
# commitées ; une version déjà dans le fichier des versions de l'essai.
# Accès extérieurs : seulement ceux de la construction des images (D-007 : Maven Central, registre npm, images de base) et
# la lecture de l'empreinte de PostgreSQL et de nginx sur Docker Hub (D-003, D-043 ; rien n'y est poussé).
. "$(dirname "$0")/../publication/commun.sh"

REGISTRE_IMAGE="registry:2.8.3"
REGISTRE_PORT=5000
SITE_PORT=5443
SORTIE="$HANGAR_RACINE/.publication"
BACKEND="$HANGAR_RACINE/hangar-backend"; FRONTEND="$HANGAR_RACINE/hangar-frontend"; SITE="$HANGAR_RACINE/hangar-site"
MINIMUM=""; ADRESSE_SITE=""; ADRESSE_REGISTRE=""

action="${1:-}"; shift || true
while (($#)); do
  case "$1" in
    --backend) BACKEND="$2"; shift ;;
    --frontend) FRONTEND="$2"; shift ;;
    --site) SITE="$2"; shift ;;
    --sortie) SORTIE="$2"; shift ;;
    --minimum-from) MINIMUM="$2"; shift ;;
    --adresse-site) ADRESSE_SITE="$2"; shift ;;
    --adresse-registre) ADRESSE_REGISTRE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
mkdir -p "$SORTIE"; SORTIE="$(cd "$SORTIE" && pwd)"
TLS="$SORTIE/tls"
# servir et arreter reprennent les adresses de la dernière publication (certificat et écoutes les mêmes).
if [[ "$action" == servir && -z "$ADRESSE_SITE$ADRESSE_REGISTRE" && -f "$TLS/adresses" ]]; then
  ADRESSE_SITE="$(sed -n 's/^site=//p' "$TLS/adresses")"; ADRESSE_REGISTRE="$(sed -n 's/^registre=//p' "$TLS/adresses")"
fi
# Adresse du site écrite dans le fichier des versions et l'installeur : celle que verront les clients (une VM qemu voit
# l'hôte à 10.0.2.2). Le site est toujours servi sur 127.0.0.1:5443 ; le certificat d'essai couvre les deux adresses.
ADRESSE_SITE="${ADRESSE_SITE:-https://127.0.0.1:$SITE_PORT}"
LOCAL_SITE="https://127.0.0.1:$SITE_PORT"
[[ "$ADRESSE_SITE" =~ ^https://([A-Za-z0-9.-]+)(:[0-9]+)?$ ]] || echec "--adresse-site : https://<hôte>[:port] attendu"
HOTE_SITE="${BASH_REMATCH[1]}"
ADRESSE_REGISTRE="${ADRESSE_REGISTRE:-$HOTE_SITE:$REGISTRE_PORT}"
[[ "$ADRESSE_REGISTRE" =~ ^([A-Za-z0-9.-]+):[0-9]+$ ]] || echec "--adresse-registre : <hôte>:<port> attendu (sans https:// ni chemin)"
HOTE_REGISTRE="${BASH_REMATCH[1]}"

# Noms couverts par le certificat d'essai : la boucle locale, 10.0.2.2 et les adresses données.
san() {
  local h out="IP:127.0.0.1,IP:10.0.2.2,DNS:localhost"
  for h in "$HOTE_SITE" "$HOTE_REGISTRE"; do
    case "$h" in 127.0.0.1|10.0.2.2|localhost) continue ;; esac
    if [[ "$h" =~ ^[0-9.]+$ ]]; then out+=",IP:$h"; else out+=",DNS:$h"; fi
  done
  echo "$out"
}
# Écoutes publiées : 127.0.0.1, plus l'adresse donnée si c'est une IP de ce poste.
ecoutes() { # <port hôte> <port conteneur>
  local h; printf -- '-p\n127.0.0.1:%s:%s\n' "$1" "$2"
  for h in $(printf '%s\n' "$HOTE_SITE" "$HOTE_REGISTRE" | sort -u); do
    [[ "$h" =~ ^[0-9.]+$ && "$h" != 127.* ]] || continue
    ip -o -4 addr show 2>/dev/null | grep -qw "inet $h" && printf -- '-p\n%s:%s:%s\n' "$h" "$1" "$2"
  done
  return 0
}

CERT_REFAIT=0
certificats() {
  local noms; noms="$(san)"
  [[ -f "$TLS/serveur.pem" && "$(cat "$TLS/san.txt" 2>/dev/null || echo "IP:127.0.0.1,IP:10.0.2.2,DNS:localhost")" == "$noms" ]] && return 0
  mkdir -p "$TLS"; chmod 700 "$TLS"
  if [[ ! -f "$TLS/ca.pem" || ! -f "$TLS/ca.key" ]]; then
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 30 -subj "/CN=Hangar essai local CA" \
      -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign" \
      -keyout "$TLS/ca.key" -out "$TLS/ca.pem" 2>/dev/null
  fi
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=127.0.0.1" \
    -keyout "$TLS/serveur.key" -out "$TLS/serveur.csr" 2>/dev/null
  printf 'subjectAltName=%s\nextendedKeyUsage=serverAuth\n' "$noms" > "$TLS/ext.cnf"
  openssl x509 -req -in "$TLS/serveur.csr" -CA "$TLS/ca.pem" -CAkey "$TLS/ca.key" -CAcreateserial -days 30 \
    -extfile "$TLS/ext.cnf" -out "$TLS/serveur.pem" 2>/dev/null
  chmod 644 "$TLS/serveur.key" "$TLS/serveur.pem" "$TLS/ca.pem"   # lus par les conteneurs (autre uid) ; essai seulement
  rm -f "$TLS/serveur.csr" "$TLS/ext.cnf"
  echo "$noms" > "$TLS/san.txt"
  CERT_REFAIT=1
  info "certificat d'essai pour $noms (autorité $TLS/ca.pem)"
}

registre() {
  certificats
  local p; mapfile -t p < <(ecoutes "$REGISTRE_PORT" 5000)
  if (( CERT_REFAIT )) || [[ "$(docker inspect -f '{{.State.Running}}' hangar-publication-registre 2>/dev/null)" != true ]]; then
    docker rm -f hangar-publication-registre >/dev/null 2>&1 || true
    docker run -d --name hangar-publication-registre --restart unless-stopped \
      "${p[@]}" -v hangar-publication-registre:/var/lib/registry -v "$TLS:/certs:ro" \
      -e REGISTRY_HTTP_TLS_CERTIFICATE=/certs/serveur.pem -e REGISTRY_HTTP_TLS_KEY=/certs/serveur.key \
      "$REGISTRE_IMAGE" >/dev/null
    attendre 30 curl -fsS --cacert "$TLS/ca.pem" "https://127.0.0.1:$REGISTRE_PORT/v2/" || echec "registre local injoignable"
    info "registre local : https://127.0.0.1:$REGISTRE_PORT ($REGISTRE_IMAGE)"
  fi
}

servir() {
  certificats
  [[ -d "$SORTIE/site" ]] || echec "aucun site construit dans $SORTIE/site"
  docker rm -f hangar-publication-site >/dev/null 2>&1 || true
  cat > "$TLS/site.conf" <<'EOF'
server {
  listen 5443 ssl;
  ssl_certificate /certs/serveur.pem;
  ssl_certificate_key /certs/serveur.key;
  root /site;
  types { text/markdown md; text/plain txt sh sha256; application/json json; }
  location / { try_files $uri $uri/index.html $uri.html =404; }
}
EOF
  local p; mapfile -t p < <(ecoutes "$SITE_PORT" 5443)
  docker run -d --name hangar-publication-site "${p[@]}" -v "$SORTIE/site:/site:ro" \
    -v "$TLS:/certs:ro" -v "$TLS/site.conf:/etc/nginx/conf.d/default.conf:ro" "$IMG_NGINX" >/dev/null
  attendre 30 curl -fsS --cacert "$TLS/ca.pem" -o /dev/null "$LOCAL_SITE/releases/versions.json" || echec "site local injoignable"
  ok "site de l'essai : $LOCAL_SITE/ (fichier des versions : $LOCAL_SITE/releases/versions.json)"
}

case "$action" in
  servir) registre; servir; exit 0 ;;
  arreter)
    docker rm -f hangar-publication-site hangar-publication-registre >/dev/null 2>&1 || true
    ok "registre et site locaux arrêtés (fichiers gardés dans $SORTIE, volume hangar-publication-registre gardé)"
    exit 0 ;;
esac

version="$action"
est_version "$version" || echec "usage : publication-locale.sh <X.Y.Z> | servir | arreter [options]"
# Refus avant toute construction.
for depot in "$DEPLOIEMENT" "$BACKEND" "$FRONTEND" $([[ -d "$SITE/.git" ]] && echo "$SITE"); do
  [[ -d "$depot/.git" || -f "$depot/.git" ]] || echec "$depot n'est pas un dépôt git"
  [[ -z "$(git -C "$depot" status --porcelain --untracked-files=no)" ]] || echec "$depot a des modifications non commitées : rien n'est construit"
done
if [[ -f "$SORTIE/versions.json" ]] && python3 -I -c 'import json,sys; sys.exit(0 if any(r["version"]==sys.argv[2] for r in json.load(open(sys.argv[1]))["releases"]) else 1)' "$SORTIE/versions.json" "$version"; then
  echec "la version $version est déjà dans $SORTIE/versions.json : rien n'est construit"
fi
[[ -n "$MINIMUM" ]] && { est_version "$MINIMUM" || echec "--minimum-from : X.Y.Z attendu"; }

debut=$(date +%s)
D="$SORTIE/$version"; rm -rf "$D"; mkdir -p "$D"
registre
printf 'site=%s\nregistre=%s\n' "$ADRESSE_SITE" "$ADRESSE_REGISTRE" > "$TLS/adresses"
"$PUBLICATION/images.sh" "$version" --registre "127.0.0.1:$REGISTRE_PORT" --registre-public "$ADRESSE_REGISTRE" --sortie "$D" \
  --backend "$BACKEND" --frontend "$FRONTEND"
"$PUBLICATION/chart.sh" "$version" --registre "127.0.0.1:$REGISTRE_PORT" --registre-public "$ADRESSE_REGISTRE" --sortie "$D" \
  --ca-file "$TLS/ca.pem"
"$PUBLICATION/installeur.sh" "$version" --sortie "$D" --versions-url "$ADRESSE_SITE/releases/versions.json" \
  --site-url "$ADRESSE_SITE"
args=(--fichier "$SORTIE/versions.json" --version "$version" --images "$D/images.json"
      --installeur-url "$ADRESSE_SITE/releases/$version/install.sh" --installeur-sha256 "$(cut -d' ' -f1 "$D/install.sh.sha256")"
      --notes "$ADRESSE_SITE/releases/$version")
[[ -f "$D/chart.json" ]] && args+=(--chart "$D/chart.json")
[[ -n "$MINIMUM" ]] && args+=(--minimum-from "$MINIMUM")
"$PUBLICATION/fichier-versions.sh" ajouter "${args[@]}"
"$PUBLICATION/site.sh" "$version" --sortie "$SORTIE/site" --publication "$D" --versions "$SORTIE/versions.json" --site "$SITE" \
  --frontend "$FRONTEND" --adresse-site "$ADRESSE_SITE"
ok "publication locale de $version en $(( $(date +%s) - debut )) s : $D ; fichier des versions $SORTIE/versions.json (images sous $ADRESSE_REGISTRE/hangar) ; rien n'a été publié (D-034)"
