#!/usr/bin/env bash
# [isolement] Rien ne sort vers l'extérieur, hors les registres publics de D-003.
#
#   outils/isolement.sh                  contrôle statique de la configuration (toujours)
#   outils/isolement.sh --dynamique      + vrais essais de connexion depuis le réseau interne de la pile lancée
#   outils/isolement.sh --dynamique --avec-registres   + vérifie qu'un registre autorisé passe par la sortie
#
# Statique : chaque adresse (URL, hôte JDBC/LDAP/SMTP…) des fichiers de configuration doit être interne (service de la
# pile, localhost) ; sortie/autorises.txt ne contient que des registres de la liste de référence D-003 ; les services
# d'essai joignables par l'application seule (serveur-tls, Q-COQUILLE-009) ne sont branchés que sur « interne » et ne
# publient aucun port.
# Dynamique : depuis un conteneur jetable sur le réseau « interne » (celui des serveurs), une connexion directe vers
# l'extérieur doit échouer, et le mandataire « sortie » doit refuser une destination non autorisée ; depuis le serveur TLS
# d'essai lui-même, aucune connexion vers l'extérieur.
# Options : --env <fichier> (au lieu de .env / .env.example), --fichier <f> (fichier de configuration en plus),
#           --reseau <nom> (réseau du conteneur d'essai ; défaut <projet>_interne).
# Code 0 : isolé ; 1 : une adresse ou une connexion fautive (fichier, ligne et hôte affichés ; jamais de secret).
. "$(dirname "$0")/lib.sh"

DYNAMIQUE=0; REGISTRES=0; ENVF=""; RESEAU=""; EXTRA=()
while (($#)); do
  case "$1" in
    --dynamique) DYNAMIQUE=1 ;;
    --avec-registres) REGISTRES=1 ;;
    --env) ENVF="$2"; shift ;;
    --fichier) EXTRA+=("$2"); shift ;;
    --reseau) RESEAU="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done

# Liste de référence D-003 (DECISIONS.md) : registres publics des dépôts proxy. Ne s'étend que par une décision.
REFERENCE_D003=(
  repo1.maven.org repo.maven.apache.org
  deb.debian.org security.debian.org archive.ubuntu.com security.ubuntu.com ports.ubuntu.com
  registry.npmjs.org
  pypi.org files.pythonhosted.org
  registry-1.docker.io auth.docker.io production.cloudflare.docker.com production.cloudfront.docker.com
  charts.helm.sh
)

fautes=0
faute() { erreur "$*"; fautes=$((fautes + 1)); }

# --- 1. Liste de sortie autorisée ⊆ D-003 ----------------------------------------------------------------------------
autorises="$DEPLOIEMENT/sortie/autorises.txt"
[[ -f "$autorises" ]] || echec "sortie/autorises.txt introuvable"
n=0
while IFS= read -r ligne; do
  n=$((n + 1))
  ligne="${ligne%%#*}"; ligne="${ligne//[[:space:]]/}"
  [[ -z "$ligne" ]] && continue
  trouve=0
  for r in "${REFERENCE_D003[@]}"; do [[ "$ligne" == "$r" ]] && trouve=1; done
  ((trouve)) || faute "sortie/autorises.txt:$n : « $ligne » n'est pas un registre public de D-003"
done < "$autorises"

# --- 2. Adresses de la configuration -----------------------------------------------------------------------------------
internes=(localhost 127.0.0.1 0.0.0.0 ::1)
while IFS= read -r s; do internes+=("$s"); done < <(sed -n 's/^  \([a-z0-9-]*\):$/\1/p' "$DEPLOIEMENT/docker-compose.yml")
# Groupes du répartiteur (upstream <nom>), qui désignent des services de la pile.
while IFS= read -r s; do internes+=("$s"); done < <(sed -n 's/^ *upstream \([a-z0-9_-]*\) *{.*/\1/p' "$DEPLOIEMENT"/repartiteur/*.conf)

[[ -n "$ENVF" ]] || { ENVF="$DEPLOIEMENT/.env"; [[ -f "$ENVF" ]] || ENVF="$DEPLOIEMENT/.env.example"; }
fichiers=("$DEPLOIEMENT/docker-compose.yml" "$ENVF" "$DEPLOIEMENT"/repartiteur/*.conf "$DEPLOIEMENT"/serveur-tls/*.conf)
backend="$(cd "$DEPLOIEMENT" && cd "$(valeur_env HANGAR_BACKEND_DIR ../hangar-backend)" 2>/dev/null && pwd || true)"
if [[ -n "$backend" && -d "$backend/src/main/resources" ]]; then
  while IFS= read -r f; do fichiers+=("$f"); done < <(find "$backend/src/main/resources" -maxdepth 2 -type f \
    \( -name 'application*.yml' -o -name 'application*.yaml' -o -name 'application*.properties' \))
fi
fichiers+=("${EXTRA[@]}")

# Variables d'environnement que la pile pose elle-même à ses serveurs (docker-compose.yml) : dans la configuration du
# serveur, la valeur par défaut d'un « ${NOM:défaut} » ainsi remplacé n'est jamais celle de la pile (ex. :
# HANGAR_UPDATES_DEFAULT_URL, vide dans la pile, adresse publique du fichier des versions par défaut, D-040). La valeur
# posée par la pile est contrôlée avec docker-compose.yml.
mapfile -t posees < <(sed -n 's/^ \{4,\}\([A-Z][A-Z0-9_]*\): .*/\1/p' "$DEPLOIEMENT/docker-compose.yml" | sort -u)
remplacee() { # <ligne> : vrai si la ligne est « …${NOM:défaut}… » avec NOM posé par la pile
  local nom
  [[ "$1" =~ \$\{([A-Z][A-Z0-9_]*): ]] || return 1
  nom="${BASH_REMATCH[1]}"
  printf '%s\n' "${posees[@]}" | grep -qxF "$nom"
}

est_interne() {
  local h="$1" i
  for i in "${internes[@]}"; do [[ "$h" == "$i" ]] && return 0; done
  [[ "$h" =~ ^127\. ]] && return 0
  # Variable non résolue (${…}) : sa valeur est contrôlée là où elle est définie (.env).
  [[ "$h" == *'$'* ]] && return 0
  return 1
}

for f in "${fichiers[@]}"; do
  [[ -f "$f" ]] || continue
  rel="${f#"$DEPLOIEMENT"/}"
  n=0
  while IFS= read -r ligne; do
    n=$((n + 1))
    [[ "$ligne" =~ ^[[:space:]]*# ]] && continue
    [[ -n "$backend" && "$f" == "$backend"/* ]] && remplacee "$ligne" && continue
    # URL (http, https, ldap(s), jdbc:postgresql, smtp, s3…) : on garde l'hôte.
    while read -r h; do
      [[ -z "$h" ]] && continue
      est_interne "$h" || faute "$rel:$n : adresse extérieure « $h »"
    done < <(grep -oE '[a-z][a-z0-9+.-]*://[^/"'"'"' ,;|]+' <<<"$ligne" \
             | sed -E 's#^[a-z0-9+.:-]*://##; s#^[^@]*@##; s#:[0-9]+$##; s#^\[##; s#\]$##' || true)
    # Variables d'hôte explicites (…_HOST=, …_HOTE=, proxyHost=).
    while read -r h; do
      [[ -z "$h" ]] && continue
      est_interne "$h" || faute "$rel:$n : hôte extérieur « $h »"
    done < <(grep -oE '(_HOST|_HOTE|[Pp]roxyHost)[=:] *[A-Za-z0-9.-]+' <<<"$ligne" | sed -E 's#^[^=:]*[=:] *##' || true)
  done < "$f"
done

# --- 2 bis. Services d'essai joignables par l'application seule (Q-COQUILLE-009, comme D-027) -------------------------
# Branchés sur le seul réseau « interne » (sans route vers l'extérieur), sans aucun port publié sur l'hôte.
SEULS_INTERNES=(serveur-tls)
if config="$(compose config --format json 2>/dev/null)"; then
  while IFS= read -r l; do [[ -n "$l" ]] && faute "$l"; done < <(python3 -I -c '
import json, sys
services = json.load(sys.stdin).get("services", {})
for nom in sys.argv[1:]:
    s = services.get(nom)
    if s is None:
        print(f"docker-compose.yml : service « {nom} » absent (essai de Q-COQUILLE-009)"); continue
    if s.get("ports"):
        print(f"docker-compose.yml : « {nom} » publie un port sur la machine hôte (joignable par les serveurs seuls)")
    reseaux = sorted((s.get("networks") or {}).keys())
    if reseaux != ["interne"]:
        print(f"docker-compose.yml : « {nom} » branché sur {reseaux} (seul « interne » permis : aucune sortie)")
    mode = s.get("network_mode")
    if mode:
        print(f"docker-compose.yml : « {nom} » a network_mode={mode} (seul le réseau « interne » permis)")
' "${SEULS_INTERNES[@]}" <<<"$config")
else
  faute "docker compose config illisible : services d'essai non contrôlables"
fi

if ((fautes)); then echec "$fautes adresse(s) non interne(s) ou hors D-003 : configuration refusée"; fi
ok "configuration : toutes les adresses sont internes ; sortie limitée à D-003 ($(grep -cvE '^\s*(#|$)' "$autorises") destinations) ; ${SEULS_INTERNES[*]} sur « interne » seul, sans port publié"

# --- 3. Essais de connexion réels ----------------------------------------------------------------------------------------
((DYNAMIQUE)) || exit 0
p="$(projet)"
RESEAU="${RESEAU:-${p}_interne}"
docker network inspect "$RESEAU" >/dev/null 2>&1 || echec "réseau $RESEAU absent : la pile $p est-elle lancée ?"
sonde() { docker run --rm --network "$RESEAU" "$IMG_ALPINE" sh -c "$1" >/dev/null 2>&1; }
# Passage par le mandataire : curl (image du répartiteur), code HTTP 2xx/3xx attendu.
par_sortie() {
  docker run --rm --network "$RESEAU" --entrypoint curl "$IMG_NGINX" -sS -o /dev/null -m "$2" -x http://sortie:3128 \
    -w '%{http_code}' "$1" 2>/dev/null | grep -qE '^[23]'
}

for cible in 1.1.1.1:443 8.8.8.8:53 9.9.9.9:443; do
  if sonde "nc -z -w 3 ${cible%:*} ${cible#*:}"; then
    faute "réseau $RESEAU : connexion directe vers $cible RÉUSSIE (doit échouer)"
  else
    ok "réseau $RESEAU : connexion directe vers $cible refusée"
  fi
done
if sonde "wget -q -T 5 -O /dev/null http://example.com/"; then
  faute "réseau $RESEAU : HTTP direct vers example.com RÉUSSI (doit échouer)"
else ok "réseau $RESEAU : HTTP direct vers example.com refusé"; fi
if sonde "nc -z -w 3 sortie 3128"; then
  if par_sortie https://example.com/ 8; then
    faute "sortie : example.com (hors D-003) ACCEPTÉ par le mandataire"
  else ok "sortie : example.com (hors D-003) refusé par le mandataire"; fi
  if ((REGISTRES)); then
    if par_sortie https://repo1.maven.org/maven2/ 20; then
      ok "sortie : repo1.maven.org (D-003) joignable par le mandataire"
    else faute "sortie : repo1.maven.org (D-003) injoignable par le mandataire"; fi
  fi
else
  faute "sortie : mandataire sortie:3128 injoignable depuis $RESEAU"
fi

# Le serveur TLS d'essai (Q-COQUILLE-009) n'a aucune sortie : essai depuis le conteneur lui-même (curl de son image).
for s in "${SEULS_INTERNES[@]}"; do
  c="$(compose ps -q "$s" 2>/dev/null | head -1)"
  if [[ -z "$c" ]]; then faute "$s : conteneur absent de la pile $p"; continue; fi
  for cible in https://1.1.1.1/ http://example.com/; do
    if docker exec "$c" curl -sS -o /dev/null -m 4 "$cible" >/dev/null 2>&1; then
      faute "$s : connexion vers $cible RÉUSSIE (doit échouer)"
    else ok "$s : connexion vers $cible refusée"; fi
  done
done

if ((fautes)); then echec "$fautes essai(s) de connexion en défaut : la pile n'est pas isolée"; fi
ok "essais de connexion : isolé"
