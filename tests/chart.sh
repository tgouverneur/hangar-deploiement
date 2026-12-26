#!/usr/bin/env bash
# Chart Helm de Hangar (X-012, RG-INSTALLATION-001 à -011), sans cluster : rendu des valeurs valables, refus avec le
# message de la règle, aucune valeur secrète dans ce que Helm garde. L'essai sur un vrai cluster : outils/essai-chart-kind.sh.
. "$(dirname "$0")/../outils/lib.sh"

CHART="$DEPLOIEMENT/chart/hangar"
cd "$HANGAR_RACINE" || exit 1
r=0
B=(--set image.registry=registry.example.org/hangar --set database.host=db.example.org --set database.existingSecret=hangar-db
   --set storage.s3.existingSecret=hangar-s3 --set ingress.host=hangar.example.org)
rendu="$(mktemp)"; trap 'rm -f "$rendu"' EXIT

attendu() { # attendu <description> <motif> : le rendu contient le motif
  if grep -qE -- "$2" "$rendu"; then ok "$1"; else erreur "$1 : « $2 » absent du rendu"; r=1; fi
}
absent() {
  if grep -qE -- "$2" "$rendu"; then erreur "$1 : « $2 » présent dans le rendu"; r=1; else ok "$1"; fi
}
refuse() { # refuse <description> <message attendu> <options…>
  local d="$1" m="$2" sortie; shift 2
  if sortie="$(helm_ template essai "$CHART" "$@" 2>&1)"; then
    erreur "$d : accepté"; r=1
  elif grep -qF -- "$m" <<<"$sortie"; then
    ok "$d : refusé (« $m »)"
  else
    erreur "$d : refusé sans le message attendu « $m » : $(tail -1 <<<"$sortie")"; r=1
  fi
}

helm_ lint --strict "$CHART" "${B[@]}" >/dev/null || { erreur "helm lint --strict"; r=1; }

# Valeurs par défaut (S3, Ingress sans TLS).
helm_ template essai "$CHART" "${B[@]}" > "$rendu" || { erreur "rendu des valeurs par défaut"; exit 1; }
attendu "deux rôles en Deployment" "name: essai-hangar-backend"
attendu "écrans" "name: essai-hangar-frontend"
attendu "2 répliques par défaut (X-002)" "replicas: 2"
attendu "remplacement une à une (RG-INSTALLATION-011)" "maxUnavailable: 0"
attendu "mode kubernetes (RG-SOCLE-133)" "value: kubernetes"
attendu "image du serveur, version de Hangar" "image: registry.example.org/hangar/hangar-backend:0\\.1\\.0"
attendu "mot de passe de la base lu dans un Secret" "name: hangar-db"
attendu "clés S3 lues dans un Secret" "key: secretKey"
attendu "Secret des clés gardé à la désinstallation (RG-INSTALLATION-008)" "helm.sh/resource-policy: keep"
attendu "Ingress : API vers les serveurs (RG-INSTALLATION-002)" "path: /api/"
attendu "Ingress : connexion unique vers les serveurs" "path: /oidc/"
attendu "sonde de disponibilité" "path: /actuator/health/readiness"
attendu "budget d'interruption (RG-INSTALLATION-005)" "kind: PodDisruptionBudget"
attendu "test du chart (RG-INSTALLATION-010)" "helm.sh/hook: test"
attendu "cookie non Secure sans HTTPS" "HANGAR_COOKIE_SECURE\$"
absent "aucune base posée par le chart (D-030)" "kind: StatefulSet"
absent "pas de ports docker par défaut (RG-INSTALLATION-007)" "essai-hangar-docker"
absent "aucun mot de passe d'administrateur par défaut (X-014)" "HANGAR_ADMIN_PASSWORD"
attendu "adresse publique donnée au serveur (ligne du jeton, essai X-013)" "value: \"http://hangar.example.org/\""

# Stockage fichier, ports docker avec TLS, mandataire, mise à l'échelle.
helm_ template essai "$CHART" "${B[@]}" --set storage.type=file --set docker.enabled=true --set docker.tls.secretName=docker-tls \
  --set proxy.http=http://proxy.example.org:3128 --set backend.autoscaling.enabled=true --set ingress.tls.secretName=hangar-tls \
  > "$rendu" || { erreur "rendu avec options"; exit 1; }
attendu "volume partagé ReadWriteMany (RG-INSTALLATION-004)" "- ReadWriteMany"
attendu "stockage fichier" "value: fichier"
attendu "ports docker : Service (RG-INSTALLATION-007)" "name: essai-hangar-docker"
attendu "ports docker : 20 par défaut" "name: docker-18019"
absent "ports docker : pas au-delà de la plage" "name: docker-18020"
attendu "ports docker : TLS au relais" "listen 18000 ssl;"
attendu "ports docker : port passé au serveur" "X-Hangar-Port-Docker"
attendu "plage transmise au serveur" "HANGAR_DOCKER_PORT_LAST"
attendu "mandataire sortant pour Java" "-Dhttp.proxyHost=proxy.example.org -Dhttp.proxyPort=3128"
attendu "mise à l'échelle (HorizontalPodAutoscaler)" "kind: HorizontalPodAutoscaler"
attendu "TLS de l'Ingress" "secretName: hangar-tls"
attendu "adresse publique en HTTPS avec le certificat de l'Ingress" "value: \"https://hangar.example.org/\""
absent "ports docker LoadBalancer : aucun port de nœud imposé" "nodePort:"

# Ports docker en NodePort : chaque port de nœud vaut le port (RG-INSTALLATION-007), et les notes le disent.
helm_ template essai "$CHART" "${B[@]}" --set docker.enabled=true --set docker.service.type=NodePort > "$rendu" \
  || { erreur "rendu NodePort"; exit 1; }
attendu "NodePort : type du Service" "type: NodePort"
attendu "NodePort : port de nœud 18000 = port" "nodePort: 18000\$"
attendu "NodePort : port de nœud 18019 = port" "nodePort: 18019\$"
# Notes (helm template ne les rend pas ; rendues sur kind par essai-chart-kind.sh) : avec NodePort, la plage des ports de nœud.
if awk '/eq .Values.docker.service.type "NodePort"/{f=1} f&&/service-node-port-range/{t=1} f&&/end/{f=0} END{exit !t}' \
     "$CHART/templates/NOTES.txt"; then ok "NodePort : les notes disent que la plage des ports de nœud doit contenir les ports"
else erreur "NodePort : notes sans la plage des ports de nœud"; r=1; fi
if [ "$(grep -cE 'nodePort: 180[01][0-9]$' "$rendu")" = 20 ]; then ok "NodePort : 20 ports de nœud, un par port"
else erreur "NodePort : $(grep -cE 'nodePort: ' "$rendu") ports de nœud au lieu de 20"; r=1; fi
paire="$(awk '/^ *port: [0-9]+$/{p=$2} /^ *nodePort: [0-9]+$/{if ($2!=p) print p" -> "$2}' "$rendu")"
[ -z "$paire" ] && ok "NodePort : nodePort égal au port partout" || { erreur "NodePort : nodePort différent du port : $paire"; r=1; }

# Secret des clés créé par le chart : marqué « créé par l'installation » (RG-INSTALLATION-008) ; aucun avec un Secret fourni.
helm_ template essai "$CHART" "${B[@]}" > "$rendu" || { erreur "rendu des clés"; exit 1; }
cles="$(awk '/^ *keys.json: /{print $2}' "$rendu" | base64 -d 2>/dev/null)"
if python3 -c 'import json,sys,base64; d=json.loads(sys.argv[1]); assert d["createdBy"]=="installation" and d["active"]=="k1"; assert len(base64.b64decode(d["keys"][0]["key"]))==32' "$cles" 2>/dev/null
then ok "Secret des clés : createdBy installation, clé k1 de 256 bits"; else erreur "Secret des clés : marqueur createdBy ou clé absents"; r=1; fi
helm_ template essai "$CHART" "${B[@]}" --set secrets.keys.existingSecret=mes-cles > "$rendu" || { erreur "rendu avec Secret fourni"; exit 1; }
absent "Secret fourni : le chart ne crée ni ne marque aucun fichier de clés" "keys.json: "
helm_ template essai "$CHART" "${B[@]}" --set ingress.enabled=false > "$rendu" || { erreur "rendu sans Ingress"; exit 1; }
absent "sans Ingress : aucune adresse publique inventée" "HANGAR_PUBLIC_URL"

# Essai X-013 : rien de ce qui est livré à l'exploitant (chart empaqueté, notes, installeur VM) ne cite de référence interne
# du dossier d'analyse (exigence, décision, règle, question…). Essai négatif : un fichier qui en cite une est refusé.
REF='\b(X|D|RG-[A-Z]+|Q-[A-Z]+|F-[A-Z]+|E-[A-Z]+|R-I)-[0-9]{2,3}\b'
if trouve="$(grep -rnE "$REF" "$CHART" "$DEPLOIEMENT/vm/install.sh")"; then
  erreur "références internes dans ce qui est livré : $(head -3 <<<"$trouve")"; r=1
else ok "aucune référence interne dans le chart ni l'installeur VM"; fi
printf '# Example (RG-INSTALLATION-001)\n' > "$rendu"
grep -qE "$REF" "$rendu" && ok "essai négatif : une référence interne est reconnue" || { erreur "motif des références internes"; r=1; }
notes="$(cat "$CHART/templates/NOTES.txt")"
grep -q "always the same token" <<<"$notes" && ok "notes : le même jeton sur chaque serveur" || { erreur "notes : jeton identique non dit"; r=1; }
grep -q "/api/v1/setup" <<<"$notes" && ok "notes : vérification par l'Ingress (curl)" || { erreur "notes : vérification par l'Ingress absente"; r=1; }
grep -q -- "--hide-notes" <<<"$notes" && ok "notes : helm test --hide-notes (le résultat ne se perd pas dans les notes)" || { erreur "notes : helm test sans --hide-notes"; r=1; }

# Refus avec le message de la règle.
refuse "registre d'images vidé (RG-INSTALLATION-001)" "Set image.registry: the registry that holds the Hangar images." \
  --set image.registry= --set database.host=db --set database.existingSecret=db --set storage.s3.existingSecret=s3 --set ingress.host=h.example.org
refuse "mot de passe de la base en clair (RG-INSTALLATION-003)" \
  "Put the database password in a Secret and set database.existingSecret." "${B[@]}" --set database.password=essai-en-clair
refuse "sans Secret de la base (RG-INSTALLATION-003)" \
  "Put the database password in a Secret and set database.existingSecret." "${B[@]}" --set database.existingSecret=
refuse "volume ReadWriteOnce et 2 répliques (RG-INSTALLATION-004)" \
  "A file blob store shared by several replicas needs a ReadWriteMany volume." "${B[@]}" --set storage.type=file \
  --set storage.file.accessMode=ReadWriteOnce
refuse "sans nom d'hôte de l'Ingress (RG-INSTALLATION-006)" "Set ingress.host" "${B[@]}" --set ingress.host=
refuse "plus de 100 ports docker (RG-INSTALLATION-007)" "docker.portRange holds 100 ports at most." "${B[@]}" \
  --set docker.enabled=true --set docker.portRange=18000-18100
refuse "valeur inconnue (schéma)" "Additional property" "${B[@]}" --set inconnue=1
# Sans image.registry : les images publiées de Hangar (registre public par défaut, D-040).
if sortie="$(helm_ template essai "$CHART" --set database.host=db.example.org --set database.existingSecret=hangar-db \
     --set storage.s3.existingSecret=hangar-s3 --set ingress.host=hangar.example.org 2>&1)" \
   && grep -qE "image: ghcr\.io/tgouverneur/hangar/hangar-(backend|frontend):0\.1\.0" <<<"$sortie"; then
  ok "registre par défaut : ghcr.io/tgouverneur/hangar"
else erreur "registre par défaut : images ghcr.io/tgouverneur/hangar absentes du rendu"; r=1; fi
# Empreintes des images (D-044). Chart du dépôt (développement, essais kind) : par étiquette seulement.
dg() { printf 'sha256:%064d' "$1"; }
helm_ template essai "$CHART" "${B[@]}" --set docker.enabled=true > "$rendu" || { erreur "rendu sans empreinte"; exit 1; }
absent "chart du dépôt : aucune empreinte (images tirées par étiquette)" "image: .*@sha256:"
attendu "chart du dépôt : relais nginx par étiquette" "image: nginx:1\.28\.0\$"
helm_ template essai "$CHART" "${B[@]}" --set image.backend.digest="$(dg 1)" --set docker.enabled=true \
  --set docker.relay.image="docker.io/library/nginx:1.28.0@$(dg 3)" > "$rendu" || { erreur "rendu avec empreinte"; exit 1; }
attendu "empreinte donnée : <registre>/hangar-backend:<version>@<empreinte>" "image: registry\.example\.org/hangar/hangar-backend:0\.1\.0@$(dg 1)\$"
attendu "empreinte du serveur seulement : écrans par étiquette" "image: registry\.example\.org/hangar/hangar-frontend:0\.1\.0\$"
attendu "relais : référence donnée telle quelle" "image: docker\.io/library/nginx:1\.28\.0@$(dg 3)\$"
helm_ template essai "$CHART" "${B[@]}" --set image.backend.digest="$(dg 1)" --set image.backend.tag=2.0.0 > "$rendu" \
  || { erreur "rendu étiquette et empreinte données"; exit 1; }
attendu "étiquette et empreinte données par l'exploitant : gardées toutes deux" "hangar-backend:2\.0\.0@$(dg 1)\$"
refuse "empreinte mal formée (schéma)" "image.backend.digest" "${B[@]}" --set image.backend.digest=sha256:abc
# Chart publié (empreintes posées par outils/publication-chart.sh --images) : une autre étiquette laisse de côté l'empreinte
# publiée, qui n'est pas la sienne.
publie="$(mktemp -d "$HANGAR_RACINE/.chart-publie-XXXXXX")"; cp -r "$CHART" "$publie/hangar"
sed -i "s/^annotations:\$/annotations:\n  hangar\/backend-digest: \"$(dg 1)\"/" "$publie/hangar/Chart.yaml"
helm_ template essai "$publie/hangar" "${B[@]}" --set image.backend.digest="$(dg 1)" > "$rendu" || { erreur "rendu publié"; exit 1; }
attendu "chart publié : empreinte publiée sur l'étiquette de la version" "hangar-backend:0\.1\.0@$(dg 1)\$"
helm_ template essai "$publie/hangar" "${B[@]}" --set image.backend.digest="$(dg 1)" --set image.backend.tag=0.1.9 > "$rendu" \
  || { erreur "rendu publié, autre étiquette"; exit 1; }
attendu "chart publié, autre étiquette : tirée par étiquette, empreinte publiée laissée de côté" "hangar-backend:0\.1\.9\$"
helm_ template essai "$publie/hangar" "${B[@]}" --set image.backend.digest= > "$rendu" || { erreur "rendu publié, empreinte vidée"; exit 1; }
attendu "chart publié, empreinte vidée : tirée par étiquette" "hangar-backend:0\.1\.0\$"
rm -rf "$publie"

# Un seul serveur sur un volume ReadWriteOnce : permis.
if helm_ template essai "$CHART" "${B[@]}" --set storage.type=file --set storage.file.accessMode=ReadWriteOnce \
     --set backend.replicas=1 >/dev/null 2>&1; then ok "une réplique sur ReadWriteOnce : acceptée"
else erreur "une réplique sur ReadWriteOnce : refusée"; r=1; fi

exit "$r"
