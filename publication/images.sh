#!/usr/bin/env bash
# Étape « images » de la publication (RG-INSTALLATION-033) : construit les images du serveur et des écrans pour la version,
# les pousse dans le registre et relève leurs empreintes ; relève aussi l'empreinte des images officielles de PostgreSQL et
# de nginx (proxy de la VM) sur Docker Hub, sans rien pousser (D-043, RG-INSTALLATION-031).
#
#   publication/images.sh <X.Y.Z> --registre <hôte[:port][/chemin]> --sortie <dossier>
#                         [--registre-public <hôte[:port][/chemin]>]
#                         [--backend <dossier>] [--frontend <dossier>] [--plateformes local|linux/amd64,linux/arm64]
#
# Sortie : <dossier>/images.json : {"backend": {"reference": "<registre>/hangar/hangar-backend:<v>", "digest": "sha256:…"}, …,
#   "postgres": {"reference": "docker.io/library/postgres:17.5", "digest": "sha256:…"}, "proxy": {"reference":
#   "docker.io/library/nginx:<étiquette>", "digest": "sha256:…"}} ; l'empreinte des deux dernières est celle de l'index
#   multi-plateforme publié par Docker Hub : l'installeur VM les tire par cette empreinte, de Docker Hub (D-043).
# --registre-public : l'adresse du même registre vue des machines qui installent, écrite dans images.json (donc dans le
# fichier des versions) à la place de --registre (essai local : on pousse sur 127.0.0.1:5000, une VM tire de 10.0.2.2:5000).
# Le serveur est construit à la version publiée (--build-arg HANGAR_VERSION) : son journal et « About » l'annoncent.
# --plateformes local (défaut de l'essai) : l'architecture du poste, docker build ; une liste : docker buildx, image multi-
# architecture (la CI : linux/amd64,linux/arm64). Registre hors boucle locale sans HANGAR_PUBLIER=oui : rien n'est poussé (D-034).
. "$(dirname "$0")/commun.sh"

version="${1:-}"; shift || true
est_version "$version" || echec "usage : images.sh <X.Y.Z> --registre r --sortie d [--backend d] [--frontend d] [--plateformes p]"
REGISTRE=""; PUBLIC=""; SORTIE=""; BACKEND="$HANGAR_RACINE/hangar-backend"; FRONTEND="$HANGAR_RACINE/hangar-frontend"; PLATEFORMES=local
while (($#)); do
  case "$1" in
    --registre) REGISTRE="$2"; shift ;;
    --registre-public) PUBLIC="$2"; shift ;;
    --sortie) SORTIE="$2"; shift ;;
    --backend) BACKEND="$2"; shift ;;
    --frontend) FRONTEND="$2"; shift ;;
    --plateformes) PLATEFORMES="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -n "$REGISTRE" && -n "$SORTIE" ]] || echec "--registre et --sortie sont obligatoires"
[[ -z "$PUBLIC" || "$PUBLIC" =~ ^[A-Za-z0-9.-]+(:[0-9]+)?(/[a-z0-9._-]+)*$ ]] \
  || echec "--registre-public : <hôte[:port][/chemin]> attendu (sans https://)"
[[ -f "$BACKEND/Dockerfile" && -f "$FRONTEND/Dockerfile" ]] || echec "Dockerfile absent de $BACKEND ou de $FRONTEND"
garde_publication "$REGISTRE"
mkdir -p "$SORTIE"

declare -A REF DIGEST

empreinte_poussee() { # <référence avec étiquette> : empreinte du manifeste dans le registre
  local ref="$1" repo="${1%:*}"
  docker image inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$ref" | grep -F "$repo@" | head -1 | cut -d@ -f2
}

construire() { # <nom> <contexte> [build-arg…]
  local nom="$1" ctx="$2"; shift 2
  local ref="$REGISTRE/hangar/hangar-$nom:$version"
  info "$nom : construction de $ref ($PLATEFORMES)"
  if [[ "$PLATEFORMES" == local ]]; then
    docker build -q -t "$ref" "$@" "$ctx" >/dev/null
    docker push -q "$ref" >/dev/null
    DIGEST[$nom]="$(empreinte_poussee "$ref")"
  else
    local meta; meta="$(mktemp)"
    docker buildx build --platform "$PLATEFORMES" --push --metadata-file "$meta" -t "$ref" "$@" "$ctx" >/dev/null
    DIGEST[$nom]="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["containerimage.digest"])' "$meta")"
    rm -f "$meta"
  fi
  [[ "${DIGEST[$nom]}" =~ ^sha256:[0-9a-f]{64}$ ]] || echec "$nom : empreinte introuvable après l'envoi"
  REF[$nom]="$ref"
}

officielle() { # <image[:étiquette]> : référence complète sur Docker Hub (postgres:17.5 → docker.io/library/postgres:17.5)
  local r="$1" premier="${1%%/*}"
  if [[ "$r" != */* ]]; then r="docker.io/library/$r"
  elif [[ "$premier" != *.* && "$premier" != *:* && "$premier" != localhost ]]; then r="docker.io/$r"; fi
  printf '%s\n' "$r"
}

relever() { # <nom> <image officielle avec étiquette> : empreinte de l'index multi-plateforme, rien n'est tiré ni poussé
  local nom="$1" ref; ref="$(officielle "$2")"
  [[ "${ref##*/}" == *:* && "$ref" != *@* ]] || echec "$nom : $ref sans étiquette, ou déjà figée par empreinte"
  info "$nom : empreinte de $ref (index officiel, rien n'est poussé)"
  DIGEST[$nom]="$(docker buildx imagetools inspect --format '{{json .Manifest}}' "$ref" \
    | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["digest"])')" || DIGEST[$nom]=""
  [[ "${DIGEST[$nom]}" =~ ^sha256:[0-9a-f]{64}$ ]] || echec "$nom : empreinte de $ref introuvable"
  REF[$nom]="$ref"
}

# Les empreintes de Docker Hub d'abord : un échec arrête avant les constructions.
relever postgres "$IMG_POSTGRES_VM"
relever proxy "$IMG_PROXY_VM"
construire backend "$BACKEND" --build-arg "HANGAR_REVISION=$(git -C "$BACKEND" rev-parse HEAD 2>/dev/null || echo UNKNOWN)" \
  --build-arg "HANGAR_VERSION=$version"
construire frontend "$FRONTEND"

# Références écrites : celles du registre public quand il est donné (mêmes chemins, mêmes empreintes) ; PostgreSQL et
# nginx gardent leur adresse sur Docker Hub.
if [[ -n "$PUBLIC" ]]; then
  for n in backend frontend; do REF[$n]="$PUBLIC${REF[$n]#"$REGISTRE"}"; done
fi
python3 -I - "$SORTIE/images.json" \
  backend "${REF[backend]}" "${DIGEST[backend]}" frontend "${REF[frontend]}" "${DIGEST[frontend]}" \
  postgres "${REF[postgres]}" "${DIGEST[postgres]}" proxy "${REF[proxy]}" "${DIGEST[proxy]}" <<'PY'
import json, sys
a = sys.argv[2:]
d = {a[i]: {"reference": a[i + 1], "digest": a[i + 2]} for i in range(0, len(a), 3)}
json.dump(d, open(sys.argv[1], "w"), indent=2)
PY
ok "images de $version poussées dans $REGISTRE${PUBLIC:+ (écrites sous $PUBLIC)}, PostgreSQL et nginx de Docker Hub ; empreintes dans $SORTIE/images.json"
