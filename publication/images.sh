#!/usr/bin/env bash
# Étape « images » de la publication (RG-INSTALLATION-033) : construit les images du serveur et des écrans pour la version,
# les pousse dans le registre, y recopie PostgreSQL et nginx (proxy de la VM), et relève les empreintes.
#
#   publication/images.sh <X.Y.Z> --registre <hôte[:port][/chemin]> --sortie <dossier>
#                         [--registre-public <hôte[:port][/chemin]>]
#                         [--backend <dossier>] [--frontend <dossier>] [--plateformes local|linux/amd64,linux/arm64]
#
# Sortie : <dossier>/images.json : {"backend": {"reference": "<registre>/hangar/hangar-backend:<v>", "digest": "sha256:…"}, …}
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

recopier() { # <nom> <image source> <étiquette>
  local nom="$1" src="$2" ref="$REGISTRE/hangar/$1:$3"
  info "$nom : recopie de $src vers $ref"
  if [[ "$PLATEFORMES" == local ]]; then
    docker pull -q "$src" >/dev/null
    docker tag "$src" "$ref"
    docker push -q "$ref" >/dev/null
    DIGEST[$nom]="$(empreinte_poussee "$ref")"
  else
    docker buildx imagetools create -t "$ref" "$src" >/dev/null
    DIGEST[$nom]="$(docker buildx imagetools inspect --format '{{json .Manifest}}' "$ref" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["digest"])')"
  fi
  [[ "${DIGEST[$nom]}" =~ ^sha256:[0-9a-f]{64}$ ]] || echec "$nom : empreinte introuvable après l'envoi"
  REF[$nom]="$ref"
}

construire backend "$BACKEND" --build-arg "HANGAR_REVISION=$(git -C "$BACKEND" rev-parse HEAD 2>/dev/null || echo UNKNOWN)" \
  --build-arg "HANGAR_VERSION=$version"
construire frontend "$FRONTEND"
recopier postgres "$IMG_POSTGRES_VM" "${IMG_POSTGRES_VM##*:}"
recopier proxy "$IMG_PROXY_VM" "${IMG_PROXY_VM##*:}"

# Références écrites : celles du registre public quand il est donné (mêmes chemins, mêmes empreintes).
if [[ -n "$PUBLIC" ]]; then
  for n in backend frontend postgres proxy; do REF[$n]="$PUBLIC${REF[$n]#"$REGISTRE"}"; done
fi
python3 -I - "$SORTIE/images.json" \
  backend "${REF[backend]}" "${DIGEST[backend]}" frontend "${REF[frontend]}" "${DIGEST[frontend]}" \
  postgres "${REF[postgres]}" "${DIGEST[postgres]}" proxy "${REF[proxy]}" "${DIGEST[proxy]}" <<'PY'
import json, sys
a = sys.argv[2:]
d = {a[i]: {"reference": a[i + 1], "digest": a[i + 2]} for i in range(0, len(a), 3)}
json.dump(d, open(sys.argv[1], "w"), indent=2)
PY
ok "images de $version poussées dans $REGISTRE${PUBLIC:+ (écrites sous $PUBLIC)} ; empreintes dans $SORTIE/images.json"
