#!/usr/bin/env bash
# [installer] Une commande, sur un poste vierge (Docker, docker compose v2, git, curl), donne Hangar qui tourne.
# Relançable ; met aussi à jour (dépôts, images, conteneurs).
#
#   outils/installer.sh [--sans-maj] [--attente <secondes>] [--reconstruire]
#
# 1. vérifie les prérequis ; crée .env depuis .env.example s'il manque (et y ajoute les ports nouveaux :
#    HANGAR_PORT_WEBHOOKS, D-027 ; HANGAR_PORT_HTTPS, RG-SOCLE-059) ;
# 2. clone les dépôts applicatifs absents à côté de hangar-deploiement, met à jour (fast-forward) ceux qui sont propres
#    sur main (sauf --sans-maj), puis leurs sous-modules (git submodule update --init --recursive : les contrats de
#    hangar-backend suivent le commit que le serveur désigne). Un sous-module seulement en retard sur ce commit ne rend pas
#    le dépôt « modifié » (maj_depot, outils/lib.sh ; essai tests/installer-maj.sh) ;
# 3. contrôle l'isolement de la configuration ([isolement]) ;
# 4. refuse une base de mauvaise version : la version majeure des données PostgreSQL déjà présentes doit être celle de
#    l'image (le schéma, lui, est contrôlé au démarrage par le serveur, X-004) ;
# 5. construit les images **dont la source a changé** (D-025) : empreinte de chaque image (commit, sous-modules,
#    modifications non commitées et fichiers nouveaux de son dossier) gardée dans .etat/images-<pile>.txt avec l'identifiant
#    de l'image construite ; même empreinte et même image : pas reconstruite (--reconstruire : toutes) ;
#    lance la pile (attente bornée ; docker compose ne recrée que les conteneurs dont l'image ou la configuration a
#    changé), puis [sante].
# Code 0 : Hangar tourne ; 1 : l'étape en défaut est nommée.
. "$(dirname "$0")/lib.sh"

MAJ=1; ATTENTE=300; RECONSTRUIRE=0
while (($#)); do
  case "$1" in
    --sans-maj) MAJ=0 ;;
    --reconstruire) RECONSTRUIRE=1 ;;
    --attente) ATTENTE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done

# 1. Prérequis
for c in docker git curl; do command -v "$c" >/dev/null || echec "prérequis absent : $c"; done
docker compose version >/dev/null 2>&1 || echec "prérequis absent : docker compose v2"
docker info >/dev/null 2>&1 || echec "Docker ne répond pas"
if [[ ! -f "$DEPLOIEMENT/.env" ]]; then
  cp "$DEPLOIEMENT/.env.example" "$DEPLOIEMENT/.env"
  info ".env créé depuis .env.example (valeurs d'essai locales)"
fi
p="$(projet)"
# Ports ajoutés après la création de piles existantes : une pile dont le .env n'a pas la variable prend un port tiré de
# HANGAR_PORT_HTTP (jamais celui d'une autre pile décalée de 100 × n) : récepteur de webhooks (D-027) HTTP + 10, HTTPS du
# répartiteur (RG-SOCLE-059) HTTP + 363 (8090 et 8443 pour la pile par défaut).
ajouter_port() {
  local nom="$1" ecart="$2" raison="$3" port
  grep -qE "^$nom=" "$DEPLOIEMENT/.env" && return 0
  port=$(( $(valeur_env HANGAR_PORT_HTTP 8080) + ecart ))
  printf '\n# %s, ajouté par installer.sh.\n%s=%s\n' "$raison" "$nom" "$port" >> "$DEPLOIEMENT/.env"
  info ".env : $nom=$port ajouté ($raison)"
}
ajouter_port HANGAR_PORT_WEBHOOKS 10 "récepteur de webhooks, D-027"
ajouter_port HANGAR_PORT_HTTPS 363 "HTTPS du répartiteur, RG-SOCLE-059"
# Jeton du setup initial (X-014, D-032, RG-ADMIN-103 : 32 caractères au moins), tiré une fois pour la pile, jamais affiché ;
# lu par outils/demo.sh pour passer le setup.
if ! grep -qE '^HANGAR_SETUP_TOKEN=.{32,}' "$DEPLOIEMENT/.env"; then
  jeton="$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')"
  [[ ${#jeton} -eq 48 ]] || echec "jeton du setup : tirage aléatoire en échec"
  printf '\n# Jeton du setup initial (X-014), tiré par installer.sh.\nHANGAR_SETUP_TOKEN=%s\n' "$jeton" >> "$DEPLOIEMENT/.env"
  info ".env : HANGAR_SETUP_TOKEN ajouté (48 caractères aléatoires, non affiché)"
fi

# Fichier de clés des secrets (RG-SECURITE-122, 123, F-SECURITE-070) : deux clés aléatoires, « k1 » active, tirées une seule
# fois pour cette pile (jamais suivi par git : secrets/ dans .gitignore) ; monté en lecture seule dans les serveurs
# (HANGAR_SECRETS_KEY_FILE). Lisible par l'utilisateur du conteneur (uid différent de celui du poste) : 0644 dans un dossier
# propre à la pile ; une installation réelle fournit son propre fichier, lisible par Hangar seul.
# Le fichier appartient à la pile, pas au clone : une pile (volumes gardés) mise à jour depuis un autre clone de
# hangar-deploiement doit garder les clés qui ont chiffré ses secrets, sinon ils deviennent illisibles. Une copie est
# gardée hors des dépôts, dans <racine>/.piles/<pile>/keys.json (droits du seul utilisateur) : un clone sans fichier la
# reprend ; un clone dont le fichier diffère est refusé, rien n'est lancé ; une pile dont la base existe déjà mais dont la
# copie est introuvable (mauvaise racine) est refusée : aucune clé n'est créée pour elle.
memo_cles="$HANGAR_RACINE/.piles/$p/keys.json"
if [[ ! -f "$DEPLOIEMENT/secrets/keys.json" ]]; then
  mkdir -p "$DEPLOIEMENT/secrets"
  if [[ -f "$memo_cles" ]]; then
    # cp garde les droits de la copie (600) : le fichier repris doit être lisible par l'utilisateur du conteneur (0644).
    ( umask 022; cp "$memo_cles" "$DEPLOIEMENT/secrets/keys.json"; chmod 0644 "$DEPLOIEMENT/secrets/keys.json" )
    info "secrets/keys.json repris de la pile $p ($memo_cles)"
  elif docker volume inspect "${p}_postgres" >/dev/null 2>&1; then
    # Pile existante (sa base est gardée) sans son fichier de clés : de nouvelles clés rendraient ses secrets illisibles.
    echec "pile $p existante (volume ${p}_postgres) sans son fichier de clés ($memo_cles ; HANGAR_RACINE=$HANGAR_RACINE ?) : aucune clé créée. Rien n'a été lancé"
  else
    cle() { head -c 32 /dev/urandom | base64 | tr -d '\n'; }
    ( umask 022; printf '{"active": "k1", "keys": [{"id": "k1", "key": "%s"}, {"id": "k2", "key": "%s"}]}\n' "$(cle)" "$(cle)" \
        > "$DEPLOIEMENT/secrets/keys.json" )
    info "secrets/keys.json créé (clés k1 et k2, k1 active)"
  fi
fi
if [[ ! -f "$memo_cles" ]]; then
  ( umask 077; mkdir -p "$(dirname "$memo_cles")"; cp "$DEPLOIEMENT/secrets/keys.json" "$memo_cles" )
elif ! cmp -s "$memo_cles" "$DEPLOIEMENT/secrets/keys.json"; then
  echec "secrets/keys.json diffère du fichier de clés de la pile $p ($memo_cles) : ses secrets seraient illisibles. Rien n'a été lancé"
fi

# 2. Dépôts applicatifs
for var in HANGAR_BACKEND_DIR HANGAR_FRONTEND_DIR; do
  rel="$(valeur_env "$var")"
  [[ -n "$rel" ]] || echec "$var absent de .env"
  dir="$(cd "$DEPLOIEMENT" && realpath -m "$rel")"
  nom="$(basename "$dir")"
  if [[ ! -d "$dir" ]]; then
    info "clonage de $nom"
    timeout 300 git clone -q --recurse-submodules -b main "$HANGAR_GIT_BASE/$nom.git" "$dir" || echec "clonage de $nom impossible"
  elif ((MAJ)) && [[ -d "$dir/.git" ]]; then
    # Avance rapide de main et sous-modules (contrats du serveur) : outils/lib.sh, essai tests/installer-maj.sh.
    code=0; maj_depot "$dir" || code=$?
    ((code != 1)) || echec "mise à jour de $nom impossible"
  fi
  [[ -f "$dir/Dockerfile" ]] || echec "$nom n'a pas de Dockerfile à sa racine ($dir) : impossible de construire son image"
done

# 3. Isolement de la configuration
"$OUTILS/isolement.sh" || echec "configuration non isolée : installation refusée"

# 4. Version de la base
image_pg="$(valeur_env HANGAR_POSTGRES_IMAGE postgres:17.5)"
attendue="${image_pg##*:}"; attendue="${attendue%%.*}"
volume="${p}_postgres"
if docker volume inspect "$volume" >/dev/null 2>&1; then
  trouvee="$(docker run --rm -v "$volume:/d:ro" "$IMG_ALPINE" sh -c 'cat /d/PG_VERSION 2>/dev/null || true' | tr -d '[:space:]')"
  if [[ -n "$trouvee" && "$trouvee" != "$attendue" ]]; then
    echec "base de mauvaise version : les données du volume $volume sont en PostgreSQL $trouvee, l'image attend $attendue. \
Rien n'a été lancé. Migrer les données (pg_upgrade, ou export/import) ou supprimer le volume si ce sont des données d'essai."
  fi
  info "base existante : PostgreSQL ${trouvee:-(vide)}, attendu $attendue"
fi

# 5. Construction, lancement, santé
info "construction des images (pile $p)"
# F-SOCLE-038 : révision du serveur construit (« About »).
dir_serveur="$(cd "$DEPLOIEMENT" && realpath -m "$(valeur_env HANGAR_BACKEND_DIR)")"
HANGAR_REVISION="$(git -C "$dir_serveur" rev-parse --short=12 HEAD 2>/dev/null || echo UNKNOWN)"
export HANGAR_REVISION
image_de() {
  compose config --format json 2>/dev/null | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["services"][sys.argv[1]]["image"])' "$1"
}
dir_ecrans="$(cd "$DEPLOIEMENT" && realpath -m "$(valeur_env HANGAR_FRONTEND_DIR)")"
mkdir -p "$DEPLOIEMENT/.etat"; registre="$DEPLOIEMENT/.etat/images-$p.txt"; touch "$registre"
declare -A sources=([backend-1]="$dir_serveur ." [frontend-1]="$dir_ecrans ." [sortie]="$DEPLOIEMENT sortie")
declare -A empreintes=()
a_construire=()
for service in backend-1 frontend-1 sortie; do
  read -r d chemin <<< "${sources[$service]}"
  e="$(empreinte "$d" "$chemin")"; empreintes[$service]="$e"
  image="$(image_de "$service")" || echec "image du service $service introuvable (docker compose config)"
  id="$(docker image inspect -f '{{.Id}}' "$image" 2>/dev/null || true)"
  if ((RECONSTRUIRE == 0)) && [[ -n "$id" ]] && grep -qxF "$service $e $id" "$registre"; then
    info "image $image : source inchangée ($e), pas reconstruite"
  else
    a_construire+=("$service")
  fi
done
if ((${#a_construire[@]})); then
  info "images à construire : ${a_construire[*]}"
  compose build -q "${a_construire[@]}" || echec "construction des images en échec"
  for service in "${a_construire[@]}"; do
    image="$(image_de "$service")" || echec "image du service $service introuvable (docker compose config)"
    id="$(docker image inspect -f '{{.Id}}' "$image" 2>/dev/null || true)"
    grep -v "^$service " "$registre" > "$registre.tmp" || true
    [[ -z "$id" ]] || printf '%s %s %s\n' "$service" "${empreintes[$service]}" "$id" >> "$registre.tmp"
    mv "$registre.tmp" "$registre"
  done
else
  info "aucune image à reconstruire"
fi
info "lancement (attente bornée à ${ATTENTE}s)"
if ! compose up -d --remove-orphans --wait --wait-timeout "$ATTENTE"; then
  compose ps -a --format '{{.Service}} {{.State}} {{.Health}}' >&2 || true
  echec "la pile $p n'a pas démarré en ${ATTENTE}s (voir : docker compose -p $p logs <service>)"
fi
# Le répartiteur résout les noms des instances à son démarrage : rechargé pour suivre celles qui viennent d'être recréées.
compose exec -T repartiteur nginx -c /etc/nginx/repartiteur/nginx.conf -s reload >/dev/null 2>&1 || echec "rechargement du répartiteur en échec"
# Serveur TLS d'essai (Q-COQUILLE-009) : sa configuration (serveur-tls/) est lue au démarrage ; si elle a changé depuis le
# dernier lancement de cette pile (empreinte dans .etat/serveur-tls-<pile>.txt), il est relancé (certificats régénérés).
tls="$(cd "$DEPLOIEMENT" && find serveur-tls -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-64)"
if [[ "$(cat "$DEPLOIEMENT/.etat/serveur-tls-$p.txt" 2>/dev/null || true)" != "$tls" ]]; then
  compose restart serveur-tls >/dev/null 2>&1 || echec "relance du serveur TLS d'essai en échec"
  info "serveur TLS d'essai relancé (configuration changée)"
  printf '%s\n' "$tls" > "$DEPLOIEMENT/.etat/serveur-tls-$p.txt"
fi
"$OUTILS/sante.sh" --attente 60 || echec "pile lancée mais pas en bonne santé"
ok "Hangar tourne : http://localhost:$(valeur_env HANGAR_PORT_HTTP 8080)/ (pile $p)"
