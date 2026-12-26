#!/usr/bin/env bash
# Essai de bout en bout de l'installeur VM sur une machine Debian 13 vierge (X-012, X-014, X-017 ; spec INSTALLATION § 7 :
# R-I-01, R-I-05, R-I-06, R-I-07, R-I-08, R-I-10, R-I-11, R-I-12, R-I-13, R-I-19 côté hôte, R-I-35 (fichier de clés),
# R-I-36, R-I-37, R-I-38 ; RG-INSTALLATION-012 à -030, -041, -042).
# La machine compte comme une pile d'essai (D-024) :
#
#   outils/verrou.sh executer pile-1 --attente 3600 -- tests/vm/essai-vm.sh <N> <N+1> <N+2> [--sortie d]
#
# Prérequis : N publiée par l'essai local (outils/publication-locale.sh N --adresse-site https://10.0.2.2:5443), N+1 et
# N+2 fabriquées par tests/vm/versions-essai.sh, registre et site de l'essai servis (outils/publication-locale.sh servir).
# Machine : tests/vm/conteneur.sh (Debian 13 avec systemd ; sans KVM, la VM qemu n'est pas praticable), supprimée en
# sortant, réussi ou non. Le jeton de setup et les mots de passe ne sont jamais affichés.
# Étapes :
#   1. refus sans root ; contrôles groupés (système non pris en charge et port 443 pris, rien écrit) ; installeur et
#      somme lus sur le site ; installation de N : Docker posé, sortie (adresse, jeton),
#      services, journal de l'installeur sans secret, certificat temporaire, HTTP → HTTPS ; --update-timeout hors de
#      60-86400 refusé (code 2), 120 s gardé dans install.conf ; keys.json marqué « createdBy: installation » ;
#   2. assistant de setup mené par l'API (tests/setup-essai.py) : jeton, chaque étape, certificat téléversé, fin, aucun
#      compte par défaut ; le proxy sert le certificat téléversé ; fichier d'essai envoyé ;
#   3. déjà installé → refus ; redémarrage de la machine → Hangar revient seul, fichier là ;
#   4. update --to N+1 (install.conf d'avant le délai des mises à jour : 600 s) : sauvegarde, page de maintenance,
#      migration, données gardées ; update --to N+1 encore : « already up to date », code 0, rien changé ;
#      PostgreSQL d'une autre version majeure → refus avec le renvoi <site>/…#postgresql ;
#   5. demande déposée comme le serveur la dépose (uid 10001), vers N+2 jamais saine : prise par hangar-update.path,
#      retour arrière automatique après le délai des mises à jour (120 s), status.json « rolled-back », base sans la
#      migration de N+2 ;
#      demande falsifiée → refusée, rien changé ;
#   6. rollback --yes → N et sa sauvegarde ; update --to N+2 avec la sauvegarde rendue illisible pendant l'attente :
#      « Rollback failed. … See <site>/docs/install/upgrade#rollback-failed. », code 4 ; sauvegarde réparée, rollback → N ;
#   7. uninstall → données gardées ; install → « Setup was already completed. », fichier là ; uninstall --purge → tout
#      retiré sauf Docker.
# Code 0 : tout est vert ; 1 : un contrôle en défaut (nommé).
set -uo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
. "$ICI/../../outils/lib.sh"

N="${1:-}"; N1="${2:-}"; N2="${3:-}"; shift 3 || true
SORTIE="$HANGAR_RACINE/.publication"
while (($#)); do
  case "$1" in
    --sortie) SORTIE="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
for v in "$N" "$N1" "$N2"; do [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || echec "usage : essai-vm.sh <N> <N+1> <N+2> [--sortie d]"; done
for v in "$N" "$N1" "$N2"; do
  grep -q "\"$v\"" "$SORTIE/versions.json" 2>/dev/null || echec "$v absente du fichier des versions de l'essai ($SORTIE/versions.json)"
done
MACHINE="$ICI/conteneur.sh"; NOM=hangar-essai-machine; HOTE=hangar.example.org
SITE="https://10.0.2.2:5443"
travail="$(mktemp -d)"; chmod 700 "$travail"
r=0
nettoyer() { "$MACHINE" arreter >/dev/null 2>&1 || true; rm -rf "$travail"; info "machine d'essai supprimée"; }
trap nettoyer EXIT
controle() { local d="$1"; shift; if "$@"; then ok "$d"; else erreur "$d"; r=1; fi; }
debut=$(date +%s)
duree() { echo "$(( $(date +%s) - debut )) s"; }
dans() { docker exec -i "$NOM" "$@"; }
# install.sh dans la machine ; sortie dans $travail/<nom>.txt, code dans $code
code=0
installeur() { # <nom> <arguments…>
  local nom="$1"; shift
  code=0; dans bash /root/install.sh "$@" > "$travail/$nom.txt" 2>&1 || code=$?
}
sortie_a() { grep -qF -- "$2" "$travail/$1.txt"; }
ip_machine() { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$NOM"; }
alea() { head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c "${1:-24}"; }
version_servie() { dans bash -c "readlink /opt/hangar/current" 2>/dev/null | sed 's#versions/##'; }
sql() { dans docker exec hangar-postgres-1 psql -U hangar -d hangar -tAc "$1" 2>/dev/null | tr -d '[:space:]'; }
table() { [[ "$(sql "select to_regclass('public.$1') is not null")" == t ]]; }
sain() { dans bash /root/install.sh status >/dev/null 2>&1; }
empreinte_servie() {
  openssl s_client -connect "$IP:443" -servername "$HOTE" </dev/null 2>/dev/null | openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2
}
fichier_200() {
  curl -sS -o /dev/null -w '%{http_code}' -k --max-time 10 --resolve "$HOTE:443:$IP" -u "$UTIL:$MDP" \
    "https://$HOTE/repository/maven-releases/org/example/essai/1.0/essai-1.0.txt" 2>/dev/null
}
connexion_200() {
  curl -sS -o /dev/null -w '%{http_code}' -k --max-time 10 --resolve "$HOTE:443:$IP" -H 'Content-Type: application/json' \
    --data-binary @"$travail/connexion.json" "https://$HOTE/api/v1/session" 2>/dev/null
}

# 0. Machine vierge ; l'autorité d'essai du registre et du site est approuvée, comme le ferait un exploitant pour un
#    registre interne (les images de Hangar viennent du registre local, D-034 ; PostgreSQL et nginx de Docker Hub, D-043).
"$MACHINE" demarrer || echec "machine d'essai"
IP="$(ip_machine)"
dans mkdir -p /usr/local/share/ca-certificates /etc/docker/certs.d/10.0.2.2:5000
docker cp "$SORTIE/tls/ca.pem" "$NOM:/usr/local/share/ca-certificates/hangar-essai.crt" >/dev/null
docker cp "$SORTIE/tls/ca.pem" "$NOM:/etc/docker/certs.d/10.0.2.2:5000/ca.crt" >/dev/null
dans update-ca-certificates >/dev/null 2>&1
controle "machine vierge : pas de Docker" bash -c "! docker exec $NOM sh -c 'command -v docker'"

# 1. Installation (R-I-01, R-I-06, F-INSTALLATION-034).
dans curl -fsS -o /root/install.sh "$SITE/releases/$N/install.sh" && dans curl -fsS -o /root/install.sh.sha256 "$SITE/releases/$N/install.sh.sha256" \
  || echec "installeur de $N introuvable sur le site de l'essai"
controle "installeur de $N et sa somme lus sur le site ; somme juste" \
  dans bash -c 'cd /root && [ "$(sha256sum install.sh | cut -d" " -f1)" = "$(cut -d" " -f1 install.sh.sha256)" ]'
dans install -m 0755 /root/install.sh /tmp/install.sh
code=0; dans su -s /bin/bash nobody -c "bash /tmp/install.sh install --yes" > "$travail/sans-root.txt" 2>&1 || code=$?
controle "sans root : « Run this installer as root (sudo). », code $code" \
  bash -c "[ $code -eq 1 ] && grep -qF 'Run this installer as root (sudo).' '$travail/sans-root.txt'"
# Contrôles groupés avant tout changement (R-I-03, R-I-04, RG-INSTALLATION-014, -015) : système annoncé comme Debian 11
# et port 443 pris par un autre programme ; les deux défauts listés ensemble, rien écrit.
dans bash -c 'mv /etc/os-release /etc/os-release.essai && sed "s/^VERSION_ID=.*/VERSION_ID=\"11\"/" /usr/lib/os-release > /etc/os-release'
dans bash -c 'cd /tmp && nohup python3 -m http.server 443 --bind 0.0.0.0 >/dev/null 2>&1 & echo $! > /root/occupant.pid'
attendre 10 dans bash -c 'ss -Hltn "sport = :443" | grep -q .'
installeur controles install --hostname "$HOTE" --version "$N" --versions-url "$SITE/releases/versions.json" --yes
controle "contrôles groupés : « Unsupported system debian 11 » et « Port 443 is already used by python3 » ensemble, code $code" \
  bash -c "[ $code -eq 1 ] && grep -qF 'Unsupported system debian 11' '$travail/controles.txt' && grep -qF 'Port 443 is already used by python3' '$travail/controles.txt' && grep -qF 'problem(s) found. Nothing was changed.' '$travail/controles.txt'"
controle "contrôles groupés : rien écrit (/etc/hangar, /opt/hangar absents ; pas de Docker)" \
  dans bash -c "[ ! -e /etc/hangar ] && [ ! -e /opt/hangar ] && ! command -v docker"
dans bash -c 'pkill -f "http[.]server 443"; mv -f /etc/os-release.essai /etc/os-release'
attendre 20 dans bash -c '! ss -Hltn "sport = :443" | grep -q .'
# Essai X-013 : --registry sans le chemin des images (hôte seul, ancienne convention) : refusé avant toute action, code 2.
installeur registre-sans-chemin install --hostname "$HOTE" --registry 10.0.2.2:5000 --version "$N" --versions-url "$SITE/releases/versions.json" --yes
controle "--registry sans chemin : refusé avant toute action (« --registry: use <host[:port]>/<path> … »), code $code, pas de Docker" \
  bash -c "[ $code -eq 2 ] && grep -qF -- '--registry: use <host[:port]>/<path>' '$travail/registre-sans-chemin.txt' && ! docker exec $NOM sh -c 'command -v docker'"
# --registry vers un chemin où les images ne sont pas : Docker est posé, puis l'image est refusée ; le message nomme la
# référence fautive, ce que Docker a répondu, ce qui reste sur la machine (Docker, pas Hangar) et le journal.
installeur mauvais-registre install --hostname "$HOTE" --registry 10.0.2.2:5000/inconnu --version "$N" --versions-url "$SITE/releases/versions.json" --yes
controle "image introuvable : code $code, référence fautive affichée (10.0.2.2:5000/inconnu/hangar-backend@sha256:…)" \
  bash -c "[ $code -eq 1 ] && grep -qE 'Cannot download the image 10\.0\.2\.2:5000/inconnu/hangar-backend@sha256:[0-9a-f]{64} of Hangar $N: ' '$travail/mauvais-registre.txt'"
controle "image introuvable : « Docker … was installed and is kept; Hangar was not installed. », pas « Nothing was installed »" \
  bash -c "grep -qE 'Docker [0-9.]+ was installed and is kept; Hangar was not installed\.' '$travail/mauvais-registre.txt' && ! grep -q 'Nothing was installed' '$travail/mauvais-registre.txt'"
controle "échec : « Installer log: /var/log/hangar/installer.log » affiché" sortie_a mauvais-registre "Installer log: /var/log/hangar/installer.log"
controle "échec : rien de Hangar posé (/opt/hangar absent)" dans bash -c "[ ! -e /opt/hangar ]"
# Délai des mises à jour hors de 60 à 86 400 s (R-I-38) : refusé avant toute action, code 2.
for d in 30 90000; do
  installeur "delai-$d" install --hostname "$HOTE" --version "$N" --versions-url "$SITE/releases/versions.json" --update-timeout "$d" --yes
  controle "--update-timeout $d : « --update-timeout: use a number of seconds between 60 and 86400. », code $code" \
    bash -c "[ $code -eq 2 ] && grep -qF -- '--update-timeout: use a number of seconds between 60 and 86400.' '$travail/delai-$d.txt'"
done
# Installation sans --registry : le fichier des versions de l'essai nomme 10.0.2.2:5000/hangar, joignable de la machine
# (essai X-013 : il nommait 127.0.0.1:5000). --timeout 300 : délai gardé pour la mise à jour vers N+2, jamais saine.
# --update-timeout 120 : délai des mises à jour gardé pour le retour arrière automatique vers N (R-I-12).
installeur install install --hostname "$HOTE" --version "$N" --versions-url "$SITE/releases/versions.json" --timeout 300 \
  --update-timeout 120 --yes
if ((code != 0)); then erreur "installation de $N : code $code"; tail -25 "$travail/install.txt" >&2; exit 1; fi
ok "installation de $N : code 0 ($(duree))"
controle "sortie : « Hangar $N is running. »" sortie_a install "Hangar $N is running."
controle "sortie : adresse https://$HOTE/" sortie_a install "Open: https://$HOTE/"
JETON="$(sed -nE 's/^Setup token: ([^ ]+) \(single use\)$/\1/p' "$travail/install.txt")"
controle "sortie : jeton de setup (${#JETON} caractères, non affiché)" test "${#JETON}" -ge 32
controle "sortie : avertissement du certificat temporaire" sortie_a install "temporary self-signed"
controle "images tirées de l'adresse du fichier des versions (10.0.2.2:5000/hangar/…)" \
  dans grep -q '^IMG_BACKEND=10\.0\.2\.2:5000/hangar/hangar-backend@sha256:' "/opt/hangar/versions/$N/images.env"
controle "PostgreSQL et nginx : images officielles de Docker Hub, tirées par empreinte (D-043)" \
  dans bash -c "grep -q '^IMG_POSTGRES=docker\.io/library/postgres@sha256:' /opt/hangar/versions/$N/images.env && grep -q '^IMG_PROXY=docker\.io/library/nginx@sha256:' /opt/hangar/versions/$N/images.env && grep -q '^POSTGRES_MAJOR=17$' /opt/hangar/versions/$N/images.env"
controle "délai gardé dans install.conf (HEALTH_TIMEOUT=300) et start_period du serveur à 300 s" \
  dans bash -c "grep -qx 'HEALTH_TIMEOUT=300' /etc/hangar/install.conf && grep -q 'start_period: 300s' /opt/hangar/versions/$N/compose.yml"
controle "délai des mises à jour gardé dans install.conf (UPDATE_TIMEOUT=120)" dans grep -qx 'UPDATE_TIMEOUT=120' /etc/hangar/install.conf
marque="$(dans python3 -I -c 'import json; d=json.load(open("/etc/hangar/keys.json")); print(d.get("createdBy"), d.get("active"), len(d["keys"]))')"
controle "keys.json créé par l'installation : « \"createdBy\": \"installation\" », clé k1 seule ($marque ; valeur non lue)" \
  test "$marque" = "installation k1 1"
controle "HANGAR_DEPLOYMENT_MODE=vm et HANGAR_PUBLIC_URL=https://$HOTE/ posés au serveur" \
  dans bash -c "docker exec hangar-backend-1 env | grep -qx 'HANGAR_DEPLOYMENT_MODE=vm' && docker exec hangar-backend-1 env | grep -qx 'HANGAR_PUBLIC_URL=https://$HOTE/'"
controle "journal du serveur : « Hangar $N (…) is up » (version publiée, pas 0.1.0-SNAPSHOT)" \
  bash -c "docker exec $NOM docker logs hangar-backend-1 2>&1 | grep -q 'Hangar $N (' && ! docker exec $NOM docker logs hangar-backend-1 2>&1 | grep -q 'SNAPSHOT'"
controle "journal du serveur : la ligne du jeton montre https://$HOTE/, aucune adresse interne" \
  bash -c "docker exec $NOM docker logs hangar-backend-1 2>&1 | grep -i 'setup token' | grep -q 'Open https://$HOTE/ in a browser' && ! docker exec $NOM docker logs hangar-backend-1 2>&1 | grep -i 'setup token' | grep -q ':8080'"
code=0; dans bash /root/install.sh token > "$travail/token.txt" 2>&1 || code=$?
controle "install.sh token : le même jeton que l'installation, code $code" \
  bash -c "[ $code -eq 0 ] && grep -qxF 'Setup token: $JETON (single use)' '$travail/token.txt'"
controle "install.sh status : « Setup: not finished » et la commande du jeton" \
  bash -c "docker exec $NOM bash /root/install.sh status | grep -q 'Setup: not finished.*install.sh token'"
controle "Docker installé par l'installeur ($(dans docker version --format '{{.Server.Version}}' 2>/dev/null))" dans docker compose version
controle "hangar.service actif et lancé au démarrage" dans bash -c "systemctl is-active hangar.service && systemctl is-enabled hangar.service"
controle "hangar-update.path actif" dans systemctl is-active hangar-update.path
controle "install.sh status : 4 services, Health: OK" dans bash -c "bash /root/install.sh status | tee /dev/stderr | grep -q 'Health: OK'"
controle "journal de l'installeur sans le jeton" bash -c "! docker exec $NOM grep -rqF -- '$JETON' /var/log/hangar /etc/hangar /opt/hangar"
mdp_base="$(dans sed -nE 's/^HANGAR_DB_PASSWORD=(.*)$/\1/p' /etc/hangar/hangar.env | head -1)"
controle "journal de l'installeur sans le mot de passe de la base" bash -c "[ -n '$mdp_base' ] && ! docker exec $NOM grep -qF -- '$mdp_base' /var/log/hangar/installer.log"
controle "secrets en 0600 (/etc/hangar/hangar.env)" test "$(dans stat -c %a /etc/hangar/hangar.env)" = 600
sujet="$(openssl s_client -connect "$IP:443" -servername "$HOTE" </dev/null 2>/dev/null | openssl x509 -noout -ext subjectAltName 2>/dev/null | tr -d ' \n')"
controle "certificat temporaire pour $HOTE ($sujet)" grep -q "DNS:$HOTE" <<<"$sujet"
code_http="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 --resolve "$HOTE:80:$IP" "http://$HOTE/")"
controle "HTTP → HTTPS : $code_http" bash -c "[[ '$code_http' =~ ^30[178]$ ]]"

# 2. Assistant de setup (X-014, D-032), certificat téléversé (R-I-08, RG-INSTALLATION-021).
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -subj "/CN=$HOTE" \
  -addext "subjectAltName=DNS:$HOTE" -keyout "$travail/tls.key" -out "$travail/tls.crt" 2>/dev/null
attendue="$(openssl x509 -in "$travail/tls.crt" -noout -fingerprint -sha256 | cut -d= -f2)"
UTIL="operateur"; MDP="$(alea 20)"
printf '{"username":"%s","password":"%s"}' "$UTIL" "$MDP" > "$travail/connexion.json"
if HANGAR_SETUP_TOKEN="$JETON" HANGAR_ESSAI_UTILISATEUR="$UTIL" HANGAR_ESSAI_MOT_DE_PASSE="$MDP" \
   python3 -I "$ICI/../setup-essai.py" "https://$HOTE" --vers "$IP:443" --mode vm \
     --certificat "$travail/tls.crt" --cle "$travail/tls.key" --fichier-essai; then
  ok "assistant de setup mené de bout en bout ($(duree))"
else
  erreur "assistant de setup"; r=1
  # Diagnostic : erreurs du journal du serveur, sans la ligne du jeton.
  dans docker logs hangar-backend-1 2>&1 | grep -vi "setup token" | grep -E "ERROR|Exception|Caused by" | tail -20 >&2
fi
servi() { [[ "$(empreinte_servie)" == "$attendue" ]]; }
attendre 10 servi
controle "le proxy sert le certificat téléversé dans l'assistant (10 s au plus)" servi
controle "certificat écrit par le serveur dans <data-dir>/hangar/tls, temporaire retiré" \
  dans bash -c "ls /var/lib/hangar/hangar/tls/ && [ ! -f /var/lib/hangar/hangar/tls/temporary ]"
code=0; dans bash /root/install.sh token > "$travail/token-fini.txt" 2>&1 || code=$?
controle "install.sh token après le setup : refus « The setup is already finished… », code $code, aucun jeton" \
  bash -c "[ $code -eq 1 ] && grep -qF 'The setup is already finished' '$travail/token-fini.txt' && ! grep -q 'Setup token:' '$travail/token-fini.txt'"

# 2 bis. Ports docker en HTTPS par le proxy (R-I-09, RG-INSTALLATION-021) : dépôt docker hosted créé par l'API, image
#        poussée puis tirée par le client docker de la machine, qui approuve le certificat téléversé.
pot="$travail/pot"
curl -sS -k -o /dev/null -c "$pot" --resolve "$HOTE:443:$IP" -H 'Content-Type: application/json' \
  --data-binary @"$travail/connexion.json" "https://$HOTE/api/v1/session"
xsrf="$(awk '$6=="XSRF-TOKEN"{print $7}' "$pot")"
port_docker="$(curl -sS -k -b "$pot" --resolve "$HOTE:443:$IP" -H 'Content-Type: application/json' -H "X-XSRF-TOKEN: $xsrf" \
  --data-binary '{"name":"essai-docker","format":"docker","kind":"hosted","online":true,"storage":{"name":"default","checkContentType":false},"hosted":{"uploadPolicy":"ALLOW"},"docker":{}}' \
  "https://$HOTE/api/v1/repositories" | python3 -I -c 'import json,sys; print((json.load(sys.stdin).get("docker") or {}).get("port") or "")' 2>/dev/null)"
if [[ "$port_docker" =~ ^180[01][0-9]$ ]]; then
  ok "dépôt docker hosted créé sur le port $port_docker (plage de l'installation 18000-18019)"
  dans mkdir -p "/etc/docker/certs.d/$HOTE:$port_docker"
  docker cp "$travail/tls.crt" "$NOM:/etc/docker/certs.d/$HOTE:$port_docker/ca.crt" >/dev/null
  img="$(dans docker inspect -f '{{.Image}}' hangar-frontend-1 2>/dev/null)"
  docker_pousse() {
    printf '%s' "$MDP" | dans docker login -u "$UTIL" --password-stdin "$HOTE:$port_docker" >/dev/null 2>&1 \
      && dans docker tag "$img" "$HOTE:$port_docker/demo/app:1.0" \
      && dans docker push -q "$HOTE:$port_docker/demo/app:1.0" >/dev/null 2>&1 \
      && dans docker rmi "$HOTE:$port_docker/demo/app:1.0" >/dev/null 2>&1 \
      && dans docker pull -q "$HOTE:$port_docker/demo/app:1.0" >/dev/null 2>&1
  }
  controle "docker login, push puis pull en HTTPS sur $HOTE:$port_docker" docker_pousse
else
  erreur "dépôt docker hosted : port « $port_docker » hors de la plage de l'installation"; r=1
fi

# 3. Déjà installé (R-I-05), redémarrage (R-I-07).
installeur deja install --yes
controle "install sur une machine installée : « Hangar is already installed (version $N)… », code $code" \
  bash -c "[ $code -eq 1 ] && grep -qF 'Hangar is already installed (version $N).' '$travail/deja.txt'"
"$MACHINE" redemarrer >/dev/null || { erreur "redémarrage de la machine"; r=1; }
attendre 300 sain
controle "après redémarrage : Hangar revient seul (status : Health: OK)" sain
attendre 60 bash -c "[ \"\$(curl -sS -o /dev/null -w '%{http_code}' -k --max-time 10 --resolve '$HOTE:443:$IP' -u '$UTIL:$MDP' 'https://$HOTE/repository/maven-releases/org/example/essai/1.0/essai-1.0.txt')\" = 200 ]"
controle "après redémarrage : fichier d'essai téléchargeable" test "$(fichier_200)" = 200

# 4. Mise à jour N → N+1 (R-I-11), page de maintenance (RG-INSTALLATION-029).
dans bash -c 'cat > /root/sonde.sh <<"EOF"
while :; do
  p=$(curl -sk --max-time 3 https://127.0.0.1/ -H "Host: hangar.example.org" 2>/dev/null | grep -o "Hangar is being updated" | head -1)
  a=$(curl -sk -o /dev/null -w "%{http_code}" --max-time 3 https://127.0.0.1/api/v1/setup -H "Host: hangar.example.org" 2>/dev/null)
  echo "$a ${p:+maintenance}" >> /root/sonde.txt; sleep 0.5
done
EOF
rm -f /root/sonde.txt; nohup bash /root/sonde.sh >/dev/null 2>&1 & echo $! > /root/sonde.pid'
# Installation d'avant le délai des mises à jour (R-I-38) : sans UPDATE_TIMEOUT dans install.conf, 600 s.
dans sed -i '/^UPDATE_TIMEOUT=/d' /etc/hangar/install.conf
installeur maj update --to "$N1" --yes
dans bash -c 'kill $(cat /root/sonde.pid)' 2>/dev/null
controle "update --to $N1 : « Hangar updated from $N to $N1. », code $code ($(duree))" \
  bash -c "[ $code -eq 0 ] && grep -qF 'Hangar updated from $N to $N1.' '$travail/maj.txt'"
controle "version en service : $(version_servie)" test "$(version_servie)" = "$N1"
controle "install.conf sans UPDATE_TIMEOUT : « Checking Hangar $N1 (up to 600 s) »" sortie_a maj "Checking Hangar $N1 (up to 600 s)"
dans bash -c "echo UPDATE_TIMEOUT=120 >> /etc/hangar/install.conf"
controle "sauvegarde de $N (dump, configuration, manifeste)" \
  dans bash -c "d=\$(ls -d /var/backups/hangar/*-$N | tail -1) && [ -s \$d/database.dump ] && [ -f \$d/manifest.json ] && ls \$d"
controle "page de maintenance vue pendant la mise à jour ($(dans grep -c maintenance /root/sonde.txt) fois), API 503" \
  dans bash -c "grep -q maintenance /root/sonde.txt && grep -q '^503' /root/sonde.txt"
controle "migration de $N1 appliquée (table essai_maj_n1)" table essai_maj_n1
# Déjà à jour (essai public 0.1.1) : update --to la version installée n'est pas un refus ; rien n'est changé.
sauvegardes_avant=$(dans bash -c 'ls -d /var/backups/hangar/*/ 2>/dev/null | wc -l')
installeur ajour update --to "$N1" --yes
controle "update --to $N1 (installée) : « Hangar $N1 is already up to date. », code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'Hangar $N1 is already up to date.' '$travail/ajour.txt' && ! grep -q 'Failed:' '$travail/ajour.txt'"
sauvegardes_apres=$(dans bash -c 'ls -d /var/backups/hangar/*/ 2>/dev/null | wc -l')
controle "déjà à jour : rien changé (version $(version_servie), sauvegardes $sauvegardes_avant → $sauvegardes_apres)" \
  test "$(version_servie):$sauvegardes_apres" = "$N1:$sauvegardes_avant"
controle "après la mise à jour : fichier d'essai là" test "$(fichier_200)" = 200
controle "après la mise à jour : le compte nommé se connecte" test "$(connexion_200)" = 200

# 4 bis. PostgreSQL d'une autre version majeure (R-I-36, RG-INSTALLATION-020, -041) : la version en place est présentée
#        comme servie par PostgreSQL 16 (essai seulement) ; update s'arrête avant tout changement, avec le renvoi à la
#        section #postgresql du site marqué dans l'installeur ; l'ancre existe sur le site.
nb_sauv() { dans bash -c 'ls -d /var/backups/hangar/*/ 2>/dev/null | wc -l'; }
avant_pg="$(nb_sauv)"
dans cp "/opt/hangar/versions/$N1/images.env" /root/images.env.essai
dans sed -i 's/^POSTGRES_MAJOR=.*/POSTGRES_MAJOR=16/' "/opt/hangar/versions/$N1/images.env"
installeur pg update --to "$N2" --yes
dans cp /root/images.env.essai "/opt/hangar/versions/$N1/images.env"
controle "PostgreSQL d'une autre version majeure : « This version needs PostgreSQL <n>; see $SITE/docs/install/upgrade#postgresql. », code $code" \
  bash -c "[ $code -eq 1 ] && grep -qE 'This version needs PostgreSQL [0-9]+; see https://10\.0\.2\.2:5443/docs/install/upgrade#postgresql\.' '$travail/pg.txt'"
servie_apres_pg="$(version_servie)"; sauv_apres_pg="$(nb_sauv)"
controle "PostgreSQL : rien changé ($servie_apres_pg en service, $sauv_apres_pg sauvegardes comme avant)" \
  test "$servie_apres_pg $sauv_apres_pg" = "$N1 $avant_pg"
ancre() { # <section> : l'ancre existe sur la page « Upgrade Hangar » du site, et /docs/install/upgrade y mène
  dans bash -c "curl -fsS '$SITE/install/upgrade' | grep -q 'id=\"$1\"' && curl -fsS -o /dev/null '$SITE/docs/install/upgrade'"
}
controle "site : ancre #postgresql de la page « Upgrade Hangar »" ancre postgresql

# 5. Mise à jour demandée comme par Hangar (RG-INSTALLATION-030), vers N+2 jamais saine : retour arrière automatique
#    (R-I-12, RG-INSTALLATION-027). Demande falsifiée d'abord (R-I-19).
deposer() { # <json>
  dans bash -c "umask 077; printf '%s' '$1' > /var/lib/hangar/hangar/update/request.tmp && chown 10001:10001 /var/lib/hangar/hangar/update/request.tmp && mv /var/lib/hangar/hangar/update/request.tmp /var/lib/hangar/hangar/update/request.json"
}
etat_maj() { dans python3 -I -c 'import json; print(json.load(open("/var/lib/hangar/hangar/update/status.json")).get("state",""))' 2>/dev/null; }
deposer '{"id":"not-an-id","version":"'"$N2"'","requestedBy":"x; rm -rf /"}'
attendre 60 bash -c "! docker exec $NOM test -f /var/lib/hangar/hangar/update/request.json"
sleep 3
controle "demande falsifiée : retirée et refusée, $N1 toujours en service ($(version_servie))" \
  bash -c "! docker exec $NOM test -f /var/lib/hangar/hangar/update/request.json && [ \"\$(docker exec $NOM readlink /opt/hangar/current)\" = versions/$N1 ]"
rid="$(python3 -I -c 'import uuid; print(uuid.uuid4())')"
deposer '{"id":"'"$rid"'","version":"'"$N2"'","requestedBy":"'"$UTIL"'"}'
info "demande vers $N2 déposée ; retour arrière attendu après le délai de santé (300 s)"
id_maj() { dans python3 -I -c 'import json; print(json.load(open("/var/lib/hangar/hangar/update/status.json")).get("id") or "")' 2>/dev/null; }
fini() { [[ "$(etat_maj)" =~ ^(succeeded|rolled-back|failed|refused)$ && "$(id_maj)" == "$rid" ]]; }
attendre 900 fini
controle "demande prise par hangar-update.path ; état final : $(etat_maj) (attendu rolled-back) ($(duree))" test "$(etat_maj)" = rolled-back
controle "status.json : message de retour arrière" \
  dans grep -qF "Update to $N2 failed" /var/lib/hangar/hangar/update/status.json
controle "retour arrière après le délai des mises à jour (120 s, et non les 300 s de --timeout)" \
  dans grep -qF "did not become healthy in 120 s" /var/lib/hangar/hangar/update/status.json
controle "après le retour arrière : $(version_servie) en service" test "$(version_servie)" = "$N1"
attendre 120 sain
controle "après le retour arrière : Health: OK" sain
sans_n2() { ! table essai_maj_n2 && table essai_maj_n1; }
controle "base sans la migration de $N2 (table essai_maj_n2 absente), avec celle de $N1" sans_n2
controle "après le retour arrière : fichier d'essai là" test "$(fichier_200)" = 200

# 6. Retour arrière à la demande (R-I-13).
installeur retour rollback --yes
controle "rollback --yes : « Changes made since … will be lost. » puis « Hangar $N was restored … », code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'will be lost.' '$travail/retour.txt' && grep -qF 'Hangar $N was restored from the backup of' '$travail/retour.txt'"
base_n() { [[ "$(version_servie)" == "$N" ]] && ! table essai_maj_n1; }
controle "après rollback : $(version_servie) en service, base de la sauvegarde (sans essai_maj_n1)" base_n
attendre 120 sain
controle "après rollback : fichier d'essai là" test "$(fichier_200)" = 200

# 6 bis. Retour arrière impossible (R-I-37, RG-INSTALLATION-027, -041) : update --to N+2 (jamais saine) ; pendant l'attente
#        de santé, la base sauvegardée est rendue illisible (un octet ajouté : sa somme ne correspond plus au manifeste,
#        essai seulement). Le retour arrière échoue : Hangar arrêté, code 4, renvoi à #rollback-failed. Sauvegarde
#        réparée, puis rollback --yes : N revient.
cat > "$travail/abimer.sh" <<FIN
for i in \$(seq 1 900); do
  if grep -q '"state": *"checking"' /var/lib/hangar/hangar/update/status.json 2>/dev/null; then
    d=\$(ls -d /var/backups/hangar/*-$N | sort | tail -1); printf x >> "\$d/database.dump"; echo "\$d" > /root/abime; exit 0
  fi
  sleep 1
done
FIN
docker cp "$travail/abimer.sh" "$NOM:/root/abimer.sh" >/dev/null
dans bash -c 'rm -f /root/abime; nohup bash /root/abimer.sh >/dev/null 2>&1 &'
installeur echec update --to "$N2" --yes
abime="$(dans cat /root/abime 2>/dev/null)"
controle "retour arrière impossible : « Rollback failed. Hangar is stopped. Backup: $abime. See $SITE/docs/install/upgrade#rollback-failed. », code $code" \
  bash -c "[ $code -eq 4 ] && [ -n '$abime' ] && grep -qxF 'Rollback failed. Hangar is stopped. Backup: $abime. See $SITE/docs/install/upgrade#rollback-failed.' '$travail/echec.txt'"
controle "retour arrière impossible : status.json « $(etat_maj) » (failed attendu)" test "$(etat_maj)" = failed
controle "retour arrière impossible : Hangar arrêté (status pas OK)" bash -c "! docker exec $NOM bash /root/install.sh status >/dev/null 2>&1"
controle "site : ancre #rollback-failed de la page « Upgrade Hangar »" ancre rollback-failed
[[ -n "$abime" ]] && dans truncate -s -1 "$abime/database.dump"
installeur repare rollback --yes
controle "sauvegarde réparée, rollback --yes : « Hangar $N was restored … », code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'Hangar $N was restored from the backup of' '$travail/repare.txt'"
attendre 120 sain
controle "après la réparation : $(version_servie) en service ($N attendu), Health: OK" bash -c "[ '$(version_servie)' = '$N' ] && docker exec $NOM bash /root/install.sh status >/dev/null 2>&1"
controle "après la réparation : fichier d'essai là" test "$(fichier_200)" = 200

# 7. Désinstallation, réinstallation (R-I-10).
installeur desinst uninstall --yes
controle "uninstall : données gardées (« Data kept in … »), code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'Data kept in /var/lib/hangar' '$travail/desinst.txt'"
controle "uninstall : plus de hangar.service, Docker gardé" \
  dans bash -c "! systemctl cat hangar.service >/dev/null 2>&1 && docker version >/dev/null"
installeur reinst install --hostname "$HOTE" --registry 10.0.2.2:5000/hangar --version "$N" --versions-url "$SITE/releases/versions.json" --yes
controle "réinstallation avec --registry 10.0.2.2:5000/hangar (même convention que image.registry)" \
  dans grep -q '^IMG_BACKEND=10\.0\.2\.2:5000/hangar/hangar-backend@sha256:' "/opt/hangar/versions/$N/images.env"
controle "réinstallation avec --registry : PostgreSQL et nginx restent ceux de Docker Hub (D-043)" \
  dans bash -c "grep -q '^IMG_POSTGRES=docker\.io/library/postgres@sha256:' /opt/hangar/versions/$N/images.env && grep -q '^IMG_PROXY=docker\.io/library/nginx@sha256:' /opt/hangar/versions/$N/images.env"
controle "réinstallation : « Configuration found … kept. » et « Setup was already completed. », pas de jeton, code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'kept.' '$travail/reinst.txt' && grep -qF 'Setup was already completed.' '$travail/reinst.txt' && ! grep -q '^Setup token' '$travail/reinst.txt'"
attendre 60 bash -c "[ \"\$(curl -sS -o /dev/null -w '%{http_code}' -k --max-time 10 --resolve '$HOTE:443:$IP' -u '$UTIL:$MDP' 'https://$HOTE/repository/maven-releases/org/example/essai/1.0/essai-1.0.txt')\" = 200 ]"
controle "réinstallation : fichier d'essai retrouvé" test "$(fichier_200)" = 200
code_setup="$(curl -sS -k --max-time 10 --resolve "$HOTE:443:$IP" "https://$HOTE/api/v1/setup")"
controle "réinstallation : l'assistant ne revient pas ($code_setup)" grep -q '"required":false' <<<"$code_setup"
installeur purge uninstall --purge --yes
controle "uninstall --purge : « … were removed. Docker was kept. », code $code" \
  bash -c "[ $code -eq 0 ] && grep -qF 'Docker was kept.' '$travail/purge.txt'"
controle "uninstall --purge : /etc/hangar, /opt/hangar, /var/lib/hangar, /var/backups/hangar retirés ; Docker là" \
  dans bash -c "[ ! -e /etc/hangar ] && [ ! -e /opt/hangar ] && [ ! -e /var/lib/hangar ] && [ ! -e /var/backups/hangar ] && docker version >/dev/null"

info "durée totale : $(duree)"
exit "$r"
