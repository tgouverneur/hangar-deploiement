#!/usr/bin/env bash
# Essai du chart Helm sur un cluster kind (X-012 ; spec INSTALLATION § 7 : R-I-22, R-I-24, R-I-25, R-I-26 sans migration,
# R-I-29 ; RG-INSTALLATION-001 à -011). Le cluster compte comme une pile d'essai (D-024) : à lancer sous [verrou]
#
#   outils/verrou.sh executer pile-2 --attente 3600 -- outils/essai-chart-kind.sh [--backend img] [--frontend img]
#
# et il est supprimé en sortant, réussi ou non. Rien n'est tiré d'un registre public pour Hangar : les images du poste
# (défaut hangar-backend:local, hangar-frontend:local, celles de la pile) sont chargées dans kind (D-034).
# Outils : <racine>/.outils/bin/{kind,helm,kubectl} (versions figées, voir <racine>/.outils/LISEZMOI).
# Étapes :
#   1. cluster (3 nœuds), contrôleur ingress-nginx (manifeste figé, empreinte contrôlée), PostgreSQL 17.5 et MinIO d'essai ;
#   2. refus : valeurs avec un mot de passe en clair -> rien posé ;
#   3. helm install --wait : 2 serveurs et 2 écrans prêts, notes, Ingress en HTTPS (certificat d'essai), helm test,
#      santé et écrans par l'Ingress, jeton de setup au journal (une ligne par serveur, jamais affiché), aucun secret
#      dans Helm ; assistant de setup mené par l'API (tests/setup-essai.py : jeton, chaque étape, fin, aucun compte
#      par défaut) ;
#   4. helm upgrade vers une autre étiquette d'image (toutes les répliques remplacées), mise à l'échelle activée
#      (HorizontalPodAutoscaler), sous des lectures continues :
#      aucune lecture perdue ; Secret des clés inchangé ;
#   5. helm upgrade vers une image absente : échec, Hangar sert toujours ; helm rollback ;
#   6. helm uninstall : plus rien de Hangar, sauf le Secret des clés (gardé) ;
#   7. réinstallation sur la même base : Secret des clés relu tel quel, Hangar sain, setup toujours fini, compte nommé.
# Code 0 : tout est vert ; 1 : un contrôle en défaut (nommé).
. "$(dirname "$0")/lib.sh"

IMG_BACKEND="hangar-backend:local"; IMG_FRONTEND="hangar-frontend:local"
while (($#)); do
  case "$1" in
    --backend) IMG_BACKEND="$2"; shift ;;
    --frontend) IMG_FRONTEND="$2"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
BIN="$HANGAR_RACINE/.outils/bin"
for o in kind helm kubectl; do [[ -x "$BIN/$o" ]] || echec "$BIN/$o absent (voir $HANGAR_RACINE/.outils/LISEZMOI)"; done
MANIFESTE_INGRESS="$HANGAR_RACINE/.outils/telechargements/ingress-nginx-kind-v1.12.1.yaml"
EMPREINTE_INGRESS="cb84b0ea747c9149cce08aef4e95b1e55f183f07299f40e7009043e960a0133f"
[[ -f "$MANIFESTE_INGRESS" ]] && [[ "$(sha256sum "$MANIFESTE_INGRESS" | cut -d' ' -f1)" == "$EMPREINTE_INGRESS" ]] \
  || echec "manifeste ingress-nginx absent ou modifié : $MANIFESTE_INGRESS"
for i in "$IMG_BACKEND" "$IMG_FRONTEND" postgres:17.5 bitnamilegacy/minio:2025.4.22; do
  docker image inspect "$i" >/dev/null 2>&1 || echec "image $i absente du poste"
done

CHART="$DEPLOIEMENT/chart/hangar"
ESSAI="$DEPLOIEMENT/tests/chart-kind"
CLUSTER="hangar-essai-chart"; NS="hangar"; REL="hangar"
VERSION="$(sed -nE 's/^appVersion: "?([^"]+)"?$/\1/p' "$CHART/Chart.yaml")"
travail="$(mktemp -d)"
export KUBECONFIG="$travail/kubeconfig"
kind() { "$BIN/kind" "$@"; }
helm() { "$BIN/helm" "$@"; }
kubectl() { "$BIN/kubectl" "$@"; }
nettoyer() {
  [[ -n "${sondeur:-}" ]] && kill "$sondeur" 2>/dev/null
  kind delete cluster --name "$CLUSTER" >/dev/null 2>&1 || true
  local t
  for t in "$VERSION" "$VERSION-essai2"; do
    docker rmi "essai.local/hangar/hangar-backend:$t" "essai.local/hangar/hangar-frontend:$t" >/dev/null 2>&1 || true
  done
  rm -rf "$travail"
  info "cluster $CLUSTER supprimé"
}
trap nettoyer EXIT
r=0
controle() { # controle <description> <commande…>
  local d="$1"; shift
  if "$@"; then ok "$d"; else erreur "$d"; r=1; fi
}
debut=$(date +%s)
duree() { echo "$(( $(date +%s) - debut )) s"; }

# 1. Cluster, Ingress, base et S3 d'essai.
kind get clusters 2>/dev/null | grep -qx "$CLUSTER" && kind delete cluster --name "$CLUSTER" >/dev/null 2>&1
kind create cluster --name "$CLUSTER" --config "$ESSAI/kind.yaml" --image kindest/node:v1.33.1 --wait 180s >/dev/null 2>&1 \
  || echec "création du cluster kind"
ok "cluster kind $CLUSTER (3 nœuds, Kubernetes 1.33.1) ($(duree))"
kubectl apply -f "$MANIFESTE_INGRESS" >/dev/null
docker tag "$IMG_BACKEND" "essai.local/hangar/hangar-backend:$VERSION"
docker tag "$IMG_FRONTEND" "essai.local/hangar/hangar-frontend:$VERSION"
docker tag "$IMG_BACKEND" "essai.local/hangar/hangar-backend:$VERSION-essai2"
docker tag "$IMG_FRONTEND" "essai.local/hangar/hangar-frontend:$VERSION-essai2"
kind load docker-image --name "$CLUSTER" "essai.local/hangar/hangar-backend:$VERSION" "essai.local/hangar/hangar-frontend:$VERSION" \
  "essai.local/hangar/hangar-backend:$VERSION-essai2" "essai.local/hangar/hangar-frontend:$VERSION-essai2" \
  postgres:17.5 bitnamilegacy/minio:2025.4.22 >/dev/null 2>&1 || echec "chargement des images dans kind"
ok "images chargées dans kind ($(duree))"
controleur_cree() { [[ -n "$(kubectl get pods -n ingress-nginx -l app.kubernetes.io/component=controller -o name)" ]]; }
attendre 120 controleur_cree || echec "contrôleur Ingress pas créé"
kubectl wait -n ingress-nginx --for=condition=Ready pod -l app.kubernetes.io/component=controller --timeout=300s >/dev/null \
  || echec "contrôleur Ingress pas prêt"
kubectl create namespace "$NS" >/dev/null
alea() { head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24; }
MDP_DB="$(alea)"; CLE_S3="essai$(alea | head -c 8)"; SECRET_S3="$(alea)"
kubectl -n "$NS" create secret generic hangar-db --from-literal=password="$MDP_DB" >/dev/null
kubectl -n "$NS" create secret generic hangar-s3 --from-literal=accessKey="$CLE_S3" --from-literal=secretKey="$SECRET_S3" >/dev/null
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=hangar.example.org" -addext "subjectAltName=DNS:hangar.example.org" \
  -keyout "$travail/tls.key" -out "$travail/tls.crt" 2>/dev/null
kubectl -n "$NS" create secret tls hangar-tls --cert "$travail/tls.crt" --key "$travail/tls.key" >/dev/null
kubectl -n "$NS" apply -f "$ESSAI/socle-essai.yaml" >/dev/null
kubectl -n "$NS" wait --for=condition=Available deploy/postgres deploy/minio --timeout=300s >/dev/null \
  || echec "PostgreSQL ou MinIO d'essai pas prêts"
ok "contrôleur ingress-nginx, PostgreSQL 17.5 et MinIO d'essai prêts ($(duree))"

URL="https://hangar.example.org:28443"
CURL=(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 --cacert "$travail/tls.crt" --resolve hangar.example.org:28443:127.0.0.1)
VALEURS=(-f "$ESSAI/valeurs-essai.yaml")

# 2. Refus (R-I-24) : rien n'est posé.
if sortie="$(helm install "$REL" "$CHART" -n "$NS" "${VALEURS[@]}" --set database.password=essai-en-clair 2>&1)"; then
  erreur "mot de passe en clair accepté"; r=1
else
  controle "refusé : mot de passe de la base en clair (« $(grep -o 'Put the database password[^.]*\.' <<<"$sortie") »)" \
    test -z "$(helm list -n "$NS" -q)"
fi
controle "rien posé après le refus" test -z "$(kubectl -n "$NS" get deploy -l app.kubernetes.io/name=hangar -o name)"

# 3. Installation (R-I-22).
if ! helm install "$REL" "$CHART" -n "$NS" "${VALEURS[@]}" --wait --timeout 15m > "$travail/install.txt" 2>&1; then
  erreur "helm install --wait en échec"; tail -20 "$travail/install.txt" >&2
  kubectl -n "$NS" get pods -o wide >&2; kubectl -n "$NS" logs deploy/hangar-backend --tail=40 >&2 || true
  exit 1
fi
ok "helm install : release déployée ($(duree))"
pret() { kubectl -n "$NS" get deploy "$1" -o jsonpath='{.status.readyReplicas}'; }
controle "2 serveurs prêts" test "$(pret hangar-backend)" = 2
controle "2 écrans prêts" test "$(pret hangar-frontend)" = 2
noeuds="$(kubectl -n "$NS" get pods -l app.kubernetes.io/component=backend -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' | sort -u | wc -l)"
controle "serveurs répartis sur $noeuds nœuds (anti-affinité)" test "$noeuds" -ge 2
pdb_min() { kubectl -n "$NS" get pdb "$1" -o jsonpath='{.spec.minAvailable}' 2>/dev/null; }
controle "budgets d'interruption : serveurs minAvailable $(pdb_min hangar-backend), écrans minAvailable $(pdb_min hangar-frontend)" \
  test "$(pdb_min hangar-backend)$(pdb_min hangar-frontend)" = 11
controle "notes : adresse HTTPS" grep -q "https://hangar.example.org/" "$travail/install.txt"
controle "notes : commande du jeton de setup" grep -q 'grep -i "setup token"' "$travail/install.txt"
controle "notes : helm test" grep -q "helm test $REL -n $NS --hide-notes" "$travail/install.txt"
ecrans_200() { test "$("${CURL[@]}" "$URL/")" = 200; }
attendre 120 ecrans_200 || true
controle "écrans par l'Ingress en HTTPS : 200" test "$("${CURL[@]}" "$URL/")" = 200
code_sante="$("${CURL[@]}" "$URL/api/v1/status")"
controle "serveur par l'Ingress (/api/v1/status) : $code_sante" test "$code_sante" = 200
code_setup="$("${CURL[@]}" "$URL/api/v1/setup")"
controle "état du setup par l'Ingress (/api/v1/setup) : $code_setup" test "$code_setup" = 200
# Sans --logs : le pod de test réussi est supprimé aussitôt (hook-delete-policy), ses journaux avec.
code_test=0; helm test "$REL" -n "$NS" --hide-notes > "$travail/test.txt" 2>&1 || code_test=$?
controle "helm test (accueil et santé UP) : code $code_test, $(grep -o 'Phase: *[A-Za-z]*' "$travail/test.txt" | tr -s ' ')" \
  test "$code_test" -eq 0
journaux="$(kubectl -n "$NS" logs -l app.kubernetes.io/component=backend --tail=-1 --prefix 2>/dev/null)"
n_jeton="$(grep -ci "setup token" <<<"$journaux" || true)"
controle "une ligne « setup token » par serveur au journal : $n_jeton (jeton non affiché)" test "$n_jeton" -eq 2
# Essai X-013 : chaque ligne montre l'adresse publique (jamais celle du pod), et c'est le même jeton sur chaque serveur.
lignes_jeton="$(grep -i "setup token" <<<"$journaux")"
controle "lignes du jeton : « Open https://hangar.example.org/ … », aucune adresse de pod (:8080)" \
  bash -c '[ "$(grep -c "Open https://hangar.example.org/ in a browser" <<<"$1")" -eq 2 ] && ! grep -q ":8080" <<<"$1"' _ "$lignes_jeton"
n_jetons_distincts="$(grep -o 'enter the setup token: [^[:space:]]*' <<<"$lignes_jeton" | sort -u | wc -l)"
controle "le même jeton sur les 2 serveurs ($n_jetons_distincts jeton distinct)" test "$n_jetons_distincts" -eq 1
controle "notes : « always the same token » et vérification par l'Ingress (curl …/api/v1/setup)" \
  bash -c "grep -q 'always the same token' '$travail/install.txt' && grep -q 'https://hangar.example.org/api/v1/setup' '$travail/install.txt'"
# R-I-29 : aucun secret dans ce que Helm garde ni dans les journaux.
fuite() { # fuite <texte> : vrai si un des secrets d'essai y est
  grep -qF -e "$MDP_DB" -e "$SECRET_S3" <<<"$1"
}
cle="$(kubectl -n "$NS" get secret "$REL-keys" -o jsonpath='{.data.keys\.json}' | base64 -d | sed -nE 's/.*"key": "([^"]+)".*/\1/p')"
controle "Secret des clés créé (une clé de 256 bits)" test "$(printf '%s' "$cle" | base64 -d 2>/dev/null | wc -c)" -eq 32
aucune_fuite() { ! fuite "$1" && ! grep -qF -- "$cle" <<<"$1"; }
controle "aucun secret dans helm get values -a" aucune_fuite "$(helm get values "$REL" -n "$NS" -a)"
controle "aucun secret dans helm get notes" aucune_fuite "$(helm get notes "$REL" -n "$NS")"
controle "aucun secret dans helm get manifest, hors le Secret des clés" \
  aucune_fuite "$(helm get manifest "$REL" -n "$NS" | awk '/^---/{s=0} /^kind: Secret/{s=1} !s')"
controle "aucun secret dans les journaux des serveurs" aucune_fuite "$journaux"
empreinte_cles() { kubectl -n "$NS" get secret "$REL-keys" -o jsonpath='{.data.keys\.json}' | sha256sum | cut -c1-16; }
cles_avant="$(empreinte_cles)"

# Assistant de setup mené par l'API (X-014, D-032, R-I-22) : jeton lu au journal, comme l'indiquent les notes ; chaque
# étape (pas de certificat sur Kubernetes : D-031) ; fin ; aucun compte par défaut.
JETON="$(grep -o 'enter the setup token: [^[:space:]]*' <<<"$journaux" | head -1 | sed 's/^enter the setup token: //')"
UTIL="operateur"; MDP="$(alea)"
if HANGAR_SETUP_TOKEN="$JETON" HANGAR_ESSAI_UTILISATEUR="$UTIL" HANGAR_ESSAI_MOT_DE_PASSE="$MDP" \
   python3 -I "$DEPLOIEMENT/tests/setup-essai.py" "https://hangar.example.org" --vers 127.0.0.1:28443 --mode kubernetes; then
  ok "assistant de setup mené de bout en bout sur Kubernetes ($(duree))"
else
  erreur "assistant de setup sur Kubernetes"; r=1
  # Diagnostic : erreurs du journal des serveurs, sans la ligne du jeton.
  kubectl -n "$NS" logs -l app.kubernetes.io/component=backend --tail=-1 --prefix 2>/dev/null | grep -vi "setup token" \
    | grep -E "ERROR|Exception|Caused by" | tail -20 >&2
fi
setup_fini() { curl -sS --max-time 10 --cacert "$travail/tls.crt" \
  --resolve hangar.example.org:28443:127.0.0.1 "$URL/api/v1/setup" | grep -q '"required":false'; }

# Lectures continues par l'Ingress (écrans et API) pendant les mises à jour.
sonder() {
  while :; do
    printf '%s %s\n' "$("${CURL[@]}" "$URL/api/v1/status" 2>/dev/null)" "$("${CURL[@]}" "$URL/" 2>/dev/null)" >> "$travail/sonde.txt"
    sleep 0.2
  done
}
bilan_sonde() { # bilan_sonde <description>
  local total mauvais
  total="$(wc -l < "$travail/sonde.txt")"; mauvais="$(grep -vc '^200 200$' "$travail/sonde.txt" || true)"
  if ((total > 0 && mauvais == 0)); then ok "$1 : $total lectures doubles, toutes 200"
  else erreur "$1 : $mauvais sur $total lectures pas 200 ($(grep -v '^200 200$' "$travail/sonde.txt" | sort | uniq -c | tr '\n' ';'))"; r=1; fi
  : > "$travail/sonde.txt"
}

# 4. Mise à jour vers une autre étiquette : toutes les répliques remplacées une à une (R-I-26, sans migration).
: > "$travail/sonde.txt"; sonder & sondeur=$!
avant="$(kubectl -n "$NS" get pods -l app.kubernetes.io/instance="$REL" -o name | sort)"
if helm upgrade "$REL" "$CHART" -n "$NS" "${VALEURS[@]}" --set image.backend.tag="$VERSION-essai2" \
     --set image.frontend.tag="$VERSION-essai2" --set backend.autoscaling.enabled=true \
     --wait --timeout 15m > "$travail/upgrade.txt" 2>&1; then
  ok "helm upgrade (révision 2) ($(duree))"
else
  erreur "helm upgrade en échec"; tail -5 "$travail/upgrade.txt" >&2; r=1
fi
sleep 3; kill "$sondeur"; wait "$sondeur" 2>/dev/null || true; sondeur=""
bilan_sonde "pendant helm upgrade"
# Les anciennes répliques finissent leur arrêt propre (preStop, délai de grâce) : on attend leur disparition.
# shellcheck disable=SC2086
kubectl -n "$NS" wait --for=delete $avant --timeout=180s >/dev/null 2>&1 || true
apres="$(kubectl -n "$NS" get pods -l app.kubernetes.io/instance="$REL" -o name | sort)"
controle "toutes les répliques remplacées ($(wc -l <<<"$avant") avant, $(wc -l <<<"$apres") après, aucune en commun)" test -z "$(comm -12 <(echo "$avant") <(echo "$apres"))"
controle "Secret des clés inchangé après helm upgrade (RG-INSTALLATION-008)" test "$(empreinte_cles)" = "$cles_avant"
hpa="$(kubectl -n "$NS" get hpa hangar-backend -o jsonpath='{.spec.minReplicas}-{.spec.maxReplicas}' 2>/dev/null)"
controle "mise à l'échelle des serveurs activée par helm upgrade : HorizontalPodAutoscaler $hpa (2-6)" test "$hpa" = 2-6

# 5. Mise à jour vers une image absente : échec, Hangar sert toujours (maxUnavailable 0) ; retour arrière.
: > "$travail/sonde.txt"; sonder & sondeur=$!
if helm upgrade "$REL" "$CHART" -n "$NS" "${VALEURS[@]}" --set image.backend.tag=absente-essai --wait --timeout 90s \
     > "$travail/upgrade-ko.txt" 2>&1; then
  erreur "helm upgrade vers une image absente réussi"; r=1
else
  ok "helm upgrade vers une image absente : en échec (attendu)"
fi
bilan_sonde "pendant l'échec de la mise à jour"
if helm rollback "$REL" 2 -n "$NS" --wait --timeout 10m >/dev/null 2>&1; then ok "helm rollback vers la révision 2"
else erreur "helm rollback en échec"; r=1; fi
sleep 3; kill "$sondeur"; wait "$sondeur" 2>/dev/null || true; sondeur=""
bilan_sonde "pendant helm rollback"
deux_prets() { test "$(pret hangar-backend)" = 2; }
attendre 180 deux_prets || true
controle "après le retour arrière : serveurs prêts : $(pret hangar-backend) (2 attendus)" deux_prets
test_chart() { helm test "$REL" -n "$NS" >/dev/null 2>&1; }
controle "après le retour arrière : helm test" test_chart

# 6. Désinstallation (F-INSTALLATION-011) : le Secret des clés reste.
if helm uninstall "$REL" -n "$NS" --wait --timeout 5m >/dev/null 2>&1; then ok "helm uninstall"; else erreur "helm uninstall"; r=1; fi
controle "plus aucun Deployment ni Service de Hangar" \
  test -z "$(kubectl -n "$NS" get deploy,svc,ingress,pdb -l app.kubernetes.io/name=hangar -o name)"
controle "Secret des clés gardé, inchangé" test "$(empreinte_cles 2>/dev/null)" = "$cles_avant"

# 7. Réinstallation sur la même base (R-I-25) : le Secret des clés gardé est relu, pas recréé ; Hangar redémarre.
if helm install "$REL" "$CHART" -n "$NS" "${VALEURS[@]}" --wait --timeout 15m >/dev/null 2>&1; then
  ok "réinstallation sur la même base ($(duree))"
else
  erreur "réinstallation en échec"; r=1
fi
controle "réinstallation : Secret des clés relu, inchangé" test "$(empreinte_cles)" = "$cles_avant"
controle "réinstallation : 2 serveurs prêts" test "$(pret hangar-backend)" = 2
controle "réinstallation : helm test" test_chart
controle "réinstallation : setup toujours fini (l'assistant ne revient pas)" setup_fini
connexion() { test "$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 --cacert "$travail/tls.crt" \
  --resolve hangar.example.org:28443:127.0.0.1 -H 'Content-Type: application/json' \
  --data-binary "{\"username\":\"$UTIL\",\"password\":\"$MDP\"}" "$URL/api/v1/session")" = 200; }
controle "réinstallation : le compte nommé du setup se connecte" connexion
helm uninstall "$REL" -n "$NS" --wait --timeout 5m >/dev/null 2>&1 || true

info "durée totale : $(duree)"
exit "$r"
