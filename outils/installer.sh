#!/usr/bin/env bash
# [installer] Une commande, sur un poste vierge (Docker, docker compose v2, git, curl), donne Hangar qui tourne.
# Relançable ; met aussi à jour (dépôts, images, conteneurs).
#
#   outils/installer.sh [--sans-maj] [--attente <secondes>]
#
# 1. vérifie les prérequis ; crée .env depuis .env.example s'il manque ;
# 2. clone les dépôts applicatifs absents à côté de hangar-deploiement, met à jour (fast-forward) ceux qui sont propres
#    sur main (sauf --sans-maj) ;
# 3. contrôle l'isolement de la configuration ([isolement]) ;
# 4. refuse une base de mauvaise version : la version majeure des données PostgreSQL déjà présentes doit être celle de
#    l'image (le schéma, lui, est contrôlé au démarrage par le serveur, X-004) ;
# 5. construit les images, lance la pile (attente bornée), puis [sante].
# Code 0 : Hangar tourne ; 1 : l'étape en défaut est nommée.
. "$(dirname "$0")/lib.sh"

MAJ=1; ATTENTE=300
while (($#)); do
  case "$1" in
    --sans-maj) MAJ=0 ;;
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
    branche="$(git -C "$dir" branch --show-current)"
    if [[ "$branche" == main && -z "$(git -C "$dir" status --porcelain)" ]]; then
      timeout 120 git -C "$dir" pull -q --ff-only || echec "mise à jour de $nom impossible (git pull --ff-only)"
      # Le serveur embarque les contrats en sous-module : git pull ne le suit pas (défaut vu en vague 1).
      timeout 120 git -C "$dir" submodule update -q --init --recursive || echec "mise à jour des sous-modules de $nom impossible"
      info "$nom à jour ($(git -C "$dir" rev-parse --short HEAD))"
    else
      info "$nom non mis à jour (branche ${branche:-détachée}, ou modifications locales) : laissé tel quel"
    fi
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
compose build -q || echec "construction des images en échec"
info "lancement (attente bornée à ${ATTENTE}s)"
if ! compose up -d --remove-orphans --wait --wait-timeout "$ATTENTE"; then
  compose ps -a --format '{{.Service}} {{.State}} {{.Health}}' >&2 || true
  echec "la pile $p n'a pas démarré en ${ATTENTE}s (voir : docker compose -p $p logs <service>)"
fi
# Le répartiteur résout les noms des instances à son démarrage : rechargé pour suivre celles qui viennent d'être recréées.
compose exec -T repartiteur nginx -c /etc/nginx/repartiteur/nginx.conf -s reload >/dev/null 2>&1 || echec "rechargement du répartiteur en échec"
"$OUTILS/sante.sh" --attente 60 || echec "pile lancée mais pas en bonne santé"
ok "Hangar tourne : http://localhost:$(valeur_env HANGAR_PORT_HTTP 8080)/ (pile $p)"
