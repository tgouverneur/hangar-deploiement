# Fonctions communes des étapes de publication (X-016, RG-INSTALLATION-033, -034). À sourcer.
# Chaque étape est un script de ce dossier, appelé à l'identique par le workflow GitHub Actions
# (.github/workflows/release.yml, sur GitHub : D-040, D-041) et par l'essai local (outils/publication-locale.sh).
# shellcheck shell=bash disable=SC2034
. "$(cd "$(dirname "${BASH_SOURCE[0]}")/../outils" && pwd)/lib.sh"

PUBLICATION="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Images tierces de la pile VM : les images officielles de Docker Hub, jamais recopiées ; la publication relève l'empreinte
# de leur index et l'écrit dans le fichier des versions, l'installeur les tire par elle (D-043, RG-INSTALLATION-031).
IMG_POSTGRES_VM="$(valeur_env HANGAR_POSTGRES_IMAGE postgres:17.5)"
IMG_PROXY_VM="$IMG_NGINX"

est_version() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; }

# Un registre « local » (boucle locale) reçoit l'essai ; tout autre registre est une publication vers l'extérieur.
registre_local() {
  local hote="${1%%/*}"; hote="${hote%%:*}"
  [[ "$hote" == 127.* || "$hote" == localhost ]]
}

# D-034, D-041 : rien n'est publié vers l'extérieur sans HANGAR_PUBLIER=oui (variable du dépôt GitHub, posée au feu vert de
# publication ; comme outils/publication-chart.sh du lot Helm). Une étape qui
# publierait s'arrête ici, sans erreur : « Publishing is disabled (D-034). ».
garde_publication() { # <destination>
  if ! registre_local "$1" && [[ "${HANGAR_PUBLIER:-}" != "oui" ]]; then
    printf 'Publishing is disabled (D-034). Nothing was sent to %s.\n' "$1"
    exit 0
  fi
}
