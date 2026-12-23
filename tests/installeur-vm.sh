#!/usr/bin/env bash
# Essai rapide, sans VM ni réseau, de l'installeur VM et du pipeline de publication (joué par outils/controler.sh deploiement).
# L'essai complet sur une VM Debian vierge est tests/vm/ (vm.sh, versions-essai.sh ; OUTILS.md, [installeur-vm]).
#   - shellcheck de vm/install.sh, publication/*.sh, tests/vm/*.sh (hors de la liste du contrôle ordinaire) ;
#   - install.sh : aide et code 2, refus sans root (RG-INSTALLATION-013), choix de version, minimumFrom et refus
#     (RG-INSTALLATION-024, -025), image sans empreinte refusée (RG-INSTALLATION-031), demande de mise à jour falsifiée ;
#   - fichier-versions.sh : ajout, refus d'une version déjà présente, fichier mal formé refusé ;
#   - installeur.sh : marquage de la version et somme ; garde de publication (D-034).
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
D="$(cd "$ICI/.." && pwd)"
. "$D/outils/lib.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
r=0
bon()  { ok "$1"; }
faux() { erreur "$1"; r=1; }
attendu() { # <libellé> <code attendu> <motif attendu dans la sortie> -- commande…
  local lib="$1" code="$2" motif="$3"; shift 4
  local out c=0
  out="$("$@" 2>&1)" || c=$?
  if [[ "$c" == "$code" ]] && grep -qE -- "$motif" <<<"$out"; then bon "$lib"; else faux "$lib (code $c, sortie : ${out:0:300})"; fi
}

# Les motifs se développent dans $D : lancé d'un autre dossier (controler.sh), ils restaient tels quels.
(cd "$D" && docker run --rm -v "$D:/d:ro" -w /d "$IMG_SHELLCHECK" -x -S warning vm/install.sh publication/*.sh tests/vm/*.sh) \
  && bon "shellcheck vm/, publication/, tests/vm/" || faux "shellcheck vm/, publication/, tests/vm/"

I="$D/vm/install.sh"
attendu "aide : code 0" 0 "^Hangar installer" -- bash "$I" help
attendu "action inconnue : aide, code 2" 2 "Unknown option or action: frobnicate" -- bash "$I" frobnicate
attendu "option inconnue : code 2" 2 "Unknown option or action: --nope" -- bash "$I" status --nope
if [[ "$(id -u)" -ne 0 ]]; then
  attendu "sans root : refus, code 1" 1 "^Failed: Run this installer as root \(sudo\)\.$" -- bash "$I" install --yes
fi
attendu "lu sur l'entrée standard sans action : install (refus sans root ou contrôles)" 1 "Failed:" -- bash -c "bash < '$I'"

# Fichier des versions d'essai : 1.0.0, 1.1.0, 1.2.0 (minimumFrom 1.1.0), 1.3.0 sans empreinte.
dg() { printf 'sha256:%064d' "$1"; }
cat > "$T/versions.json" <<EOF
{"schemaVersion": 1, "latest": "1.2.0", "releases": [
 {"version": "1.0.0", "minimumFrom": "1.0.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.0.0", "digest": "$(dg 1)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.0.0", "digest": "$(dg 2)"}, "postgres": {"reference": "reg.example.org/hangar/postgres:17.5", "digest": "$(dg 3)"}, "proxy": {"reference": "reg.example.org/hangar/proxy:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.1.0", "minimumFrom": "1.0.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.1.0", "digest": "$(dg 5)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.1.0", "digest": "$(dg 2)"}, "postgres": {"reference": "reg.example.org/hangar/postgres:17.5", "digest": "$(dg 3)"}, "proxy": {"reference": "reg.example.org/hangar/proxy:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.2.0", "minimumFrom": "1.1.0", "images": {"backend": {"reference": "reg.example.org/hangar/hangar-backend:1.2.0", "digest": "$(dg 6)"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:1.2.0", "digest": "$(dg 2)"}, "postgres": {"reference": "reg.example.org/hangar/postgres:18.1", "digest": "$(dg 7)"}, "proxy": {"reference": "reg.example.org/hangar/proxy:1.28.0", "digest": "$(dg 4)"}}},
 {"version": "1.3.0-rc.1", "minimumFrom": "1.0.0", "images": {}},
 {"version": "1.4.0", "channel": "beta", "minimumFrom": "1.0.0", "images": {}}
]}
EOF
resolve() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VERSIONS_JSON="$2"; shift 2; resolve_release "$@"' _ "$I" "$T/versions.json" "$@"; }
attendu "dernière version stable choisie (préversion et canal beta ignorés)" 0 "^VERSION=1\.2\.0" -- resolve "" "" ""
attendu "images tirées par empreinte" 0 "IMG_BACKEND=reg\.example\.org/hangar/hangar-backend@$(dg 6)" -- resolve "" "" ""
attendu "registre remplacé (--registry <hôte>/<chemin>, comme image.registry du chart)" 0 \
  "IMG_FRONTEND=10\.0\.2\.2:5000/hangar/hangar-frontend@" -- resolve "" "1.1.0" "10.0.2.2:5000/hangar"
attendu "--registry : le chemin n'est jamais doublé" 0 "IMG_POSTGRES=mirror\.example\.org/a/b/postgres@" -- resolve "" "1.1.0" "mirror.example.org/a/b"
# Options : --registry et --timeout contrôlés avant toute action (essai X-013).
opts() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; shift; LOG_DIR=/nonexistent LOG_FILE=/nonexistent/x; parse_args install "$@"; apply_options; echo "REG=$REGISTRY_ T=$HEALTH_TIMEOUT"' _ "$I" "$@"; }
attendu "--timeout absent : 1800 s" 0 "T=1800$" -- opts
attendu "--timeout 2400 retenu" 0 "T=2400$" -- opts --timeout 2400
attendu "--timeout invalide refusé, code 2" 2 "^Failed: --timeout: use a number of seconds between 60 and 86400\.$" -- opts --timeout 10
attendu "--registry avec https:// refusé, code 2" 2 "^Failed: --registry: use <host\[:port\]>/<path>" -- opts --registry https://reg.example.org/hangar
attendu "--registry sans chemin refusé, code 2" 2 "^Failed: --registry: use" -- opts --registry reg.example.org:5000
attendu "--registry hôte/chemin retenu" 0 "REG=reg\.example\.org:5000/hangar T=" -- opts --registry reg.example.org:5000/hangar/
# Échec d'une image : la référence fautive et la réponse de Docker à l'écran ; ce qui reste dit exactement (essai X-013).
mkdir -p "$T/bin"; printf '#!/bin/sh\necho "Error response from daemon: Get \\"https://reg.example.org/v2/\\": dial tcp: lookup reg.example.org: no such host" >&2\nexit 1\n' > "$T/bin/docker"; chmod +x "$T/bin/docker"
tirer() { PATH="$T/bin:$PATH" HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; LOG_FILE=/dev/null; REL_IMG_BACKEND=reg.example.org/hangar/hangar-backend@sha256:abc REL_IMG_FRONTEND=x REL_IMG_POSTGRES=x REL_IMG_PROXY=x; DOCKER_INSTALLED="$2"; pull_images || { echo "$(pull_failure 1.1.0) $(nothing_installed)"; exit 1; }' _ "$I" "$@"; }
attendu "image refusée : référence et réponse de Docker affichées" 1 "^Cannot download the image reg\.example\.org/hangar/hangar-backend@sha256:abc of Hangar 1\.1\.0: Error response from daemon: .*no such host\. .*--registry" -- tirer ""
attendu "rien posé : « Nothing was installed. »" 1 "Nothing was installed\.$" -- tirer ""
attendu "Docker posé : « Docker 28.0.1 was installed and is kept; Hangar was not installed. »" 1 "Docker 28\.0\.1 was installed and is kept; Hangar was not installed\.$" -- tirer 28.0.1
attendu "action token connue (aide)" 0 "token +Show the setup token again" -- bash "$I" help
attendu "version majeure de PostgreSQL lue" 0 "POSTGRES_MAJOR=18" -- resolve "" "1.2.0" ""
attendu "saut au-dessus de minimumFrom refusé (RG-INSTALLATION-025)" 1 "^Update to 1\.1\.0 first\.$" -- resolve "1.0.0" "1.2.0" ""
attendu "mise à jour vers la même version refusée" 1 "^Hangar 1\.1\.0 is already installed\.$" -- resolve "1.1.0" "1.1.0" ""
attendu "retour vers une version plus ancienne refusé" 1 "older than the installed version" -- resolve "1.2.0" "1.1.0" ""
attendu "version absente du fichier refusée (RG-INSTALLATION-030)" 1 "^Hangar 9\.9\.9 is not in the versions file\.$" -- resolve "1.0.0" "9.9.9" ""
attendu "préversion jamais installée" 1 "is not in the versions file" -- resolve "" "1.3.0-rc.1" ""
python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); del d["releases"][1]["images"]["backend"]["digest"]; json.dump(d,open(sys.argv[1],"w"))' "$T/versions.json"
attendu "image sans empreinte refusée" 1 "no image 'backend' with a sha256 digest for 1\.1\.0" -- resolve "1.0.0" "1.1.0" ""

# Demande de mise à jour falsifiée (R-I-19) : refusée avant toute action.
mkdir -p "$T/data/hangar/update"
take() { HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; DATA_DIR="$2"; LOG_DIR=/nonexistent; take_request; echo "$OPT_REQ_ID $OPT_TO $OPT_REQ_BY"' _ "$I" "$T/data"; }
printf '{"id": "6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11", "version": "1.1.0; rm -rf /", "requestedBy": "admin", "requestedAt": "2026-12-22T10:00:00Z"}' > "$T/data/hangar/update/request.json"
attendu "demande falsifiée (version) refusée et retirée" 1 "Refused update request: invalid request" -- take
[[ ! -e "$T/data/hangar/update/request.json" ]] && bon "demande refusée retirée (la demande n'est jamais rejouée)" || faux "demande refusée encore là"
printf '{"id": "6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11", "version": "1.1.0", "requestedBy": "admin", "requestedAt": "2026-12-22T10:00:00Z"}' > "$T/data/hangar/update/request.json"
attendu "demande valable lue" 0 "^6f1b0a52-6d7e-4f6b-9d55-3f3b5d3f2a11 1\.1\.0 admin$" -- take

# status (essai X-013, 2e) : le service systemd ne reste pas en échec quand Hangar tourne ; « Health » dit OK, STARTING
# ou NOT OK ; jamais « Service: failed » à côté de « Health: OK ». Docker et systemd sont simulés.
statut() { # <état systemd> <états des conteneurs (une ligne par service, « ; » entre lignes)> <sain 0|1>
  HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; SVC="$2"; ETATS="$3"; SAIN="$4"; T="$5"
    load_conf() { return 0; }; apply_options() { :; }; installed_version() { echo 9.9.9; }; log() { :; }
    am_root() { return 0; }; setup_state() { echo required; }; healthy() { [[ $SAIN == 1 ]]; }
    compose() { tr ";" "\n" <<< "$ETATS"; }
    systemctl() { case "$1" in
        is-active) cat "$T/svc" 2>/dev/null || echo "$SVC" ;; is-enabled) echo enabled ;;
        start) echo active > "$T/svc"; echo "start $2" >> "$T/appels" ;; reset-failed) echo "reset $2" >> "$T/appels" ;; esac; }
    HOSTNAME_=hangar.example.org HTTPS_PORT=443 PROXY_DIR="$T/proxy" OPT=/opt/hangar PROJECT=hangar
    do_status' _ "$I" "$@" "$T/statut"
}
sains="postgres running healthy;backend running healthy;frontend running healthy;proxy running healthy"
mkdir -p "$T/statut"; rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : service en échec mais Hangar sain → service relancé, « Service: active », « Health: OK », code 0" 0 \
  "Service: active, enabled at boot" -- statut failed "$sains" 1
grep -q "^start hangar.service$" "$T/statut/appels" 2>/dev/null && bon "status : hangar.service relancé (état recalculé)" || faux "status : service en échec laissé tel quel"
rm -f "$T/statut/svc" "$T/statut/appels"
out="$(statut failed "$sains" 1 2>&1 || true)"
if grep -q "Service: failed" <<<"$out" && grep -q "Health: OK" <<<"$out"; then faux "status se contredit : ${out:0:300}"; else bon "status : jamais « Service: failed » avec « Health: OK »"; fi
rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : serveur encore « starting » → « Health: STARTING », suivre les journaux, code 1" 1 \
  "Health: STARTING .*logs -f backend" -- statut active "postgres running healthy;backend running starting;frontend running healthy;proxy running healthy" 0
attendu "status : serveur arrêté → « Health: NOT OK », code 1" 1 \
  "Health: NOT OK" -- statut active "postgres running healthy;backend exited ;frontend running healthy;proxy running healthy" 0
rm -f "$T/statut/svc" "$T/statut/appels"
attendu "status : service en échec et serveur arrêté → pas relancé, « Service: failed », « Health: NOT OK »" 1 \
  "Service: failed.*" -- statut failed "postgres running healthy;backend exited ;frontend running healthy;proxy running healthy" 0
[[ ! -e "$T/statut/appels" ]] && bon "status : rien relancé quand Hangar ne tourne pas" || faux "status : relance alors que Hangar est arrêté"
unite="$(HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; declare -f render_units' _ "$I")"
grep -q -- "--wait" <<<"$unite" && faux "hangar.service attend encore la santé (--wait)" || bon "hangar.service n'attend pas la santé des conteneurs (pas de --wait)"

# Pipeline : installeur marqué, fichier des versions, garde de publication.
P="$D/publication"
attendu "installeur marqué de sa version" 0 "installeur 2\.0\.0" -- "$P/installeur.sh" 2.0.0 --sortie "$T/pub/2.0.0" --versions-url https://site.example.org/releases/versions.json
grep -q '^HANGAR_INSTALLER_VERSION="2.0.0"$' "$T/pub/2.0.0/install.sh" && grep -q '^DEFAULT_VERSIONS_URL="https://site.example.org/releases/versions.json"$' "$T/pub/2.0.0/install.sh" \
  && bon "version et adresse du fichier des versions posées" || faux "marquage absent"
( cd "$T/pub/2.0.0" && sha256sum -c --quiet install.sh.sha256 ) && bon "somme SHA-256 de l'installeur juste" || faux "somme fausse"
printf '{"backend": {"reference": "reg.example.org/hangar/hangar-backend:2.0.0", "digest": "%s"}, "frontend": {"reference": "reg.example.org/hangar/hangar-frontend:2.0.0", "digest": "%s"}, "postgres": {"reference": "reg.example.org/hangar/postgres:17.5", "digest": "%s"}, "proxy": {"reference": "reg.example.org/hangar/proxy:1.28.0", "digest": "%s"}}' \
  "$(dg 11)" "$(dg 12)" "$(dg 13)" "$(dg 14)" > "$T/pub/2.0.0/images.json"
ajout=(--fichier "$T/pub/versions.json" --version 2.0.0 --images "$T/pub/2.0.0/images.json" --installeur-url https://site.example.org/releases/2.0.0/install.sh
       --installeur-sha256 "$(cut -d' ' -f1 "$T/pub/2.0.0/install.sh.sha256")" --notes https://site.example.org/releases/2.0.0 --date 2026-12-22)
attendu "entrée ajoutée au fichier des versions" 0 "2\.0\.0 ajoutée" -- "$P/fichier-versions.sh" ajouter "${ajout[@]}"
attendu "fichier des versions conforme au schéma" 0 "OK" -- "$P/fichier-versions.sh" verifier "$T/pub/versions.json"
attendu "version déjà présente refusée (jamais remplacée)" 1 "déjà dans" -- "$P/fichier-versions.sh" ajouter "${ajout[@]}"
printf '{"schemaVersion": 2, "releases": []}' > "$T/mauvais.json"
attendu "fichier d'un autre schemaVersion refusé" 1 "schemaVersion" -- "$P/fichier-versions.sh" verifier "$T/mauvais.json"
attendu "installeur lit le même format (HANGAR 2.0.0)" 0 "^VERSION=2\.0\.0" -- \
  env HANGAR_INSTALL_SOURCED=1 bash -c '. "$1"; VERSIONS_JSON="$2"; resolve_release "" "" ""' _ "$I" "$T/pub/versions.json"
attendu "publication vers un registre extérieur coupée (D-034)" 0 "^Publishing is disabled \(D-034\)\. Nothing was sent to ghcr\.io/example\.$" -- \
  env -u HANGAR_PUBLIER "$P/images.sh" 2.0.0 --registre ghcr.io/example --sortie "$T/pub/x"
[[ ! -e "$T/pub/x/images.json" ]] && bon "rien construit ni poussé quand la publication est coupée" || faux "images.json écrit malgré D-034"

exit "$r"
