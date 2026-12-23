#!/usr/bin/env bash
# [rejouer-preuves] Chaque fonction livrée est rejouée de bout en bout, contre la pile (ou un serveur donné).
#
#   outils/rejouer-preuves.sh [--fonction F-…]… [--module M]… [--sans-dependants] [--echantillon] [--base <url>]
#                             [--preuves <dossier>] [--analyse <dossier>] [--workers <n>] [--jobs <n>]
#
# Rejeu limité à l'impact (D-024, D-025) : --module M (répétable) garde les fonctions livrées de M **et des modules qui
# dépendent de M** (colonne « Dépend de » de hangar-analysis/modules/MODULES.md ; --sans-dependants : M seul), plus les
# --fonction ; --echantillon y ajoute, pour chaque autre module qui a des fonctions livrées, une seule d'entre elles (la
# première, par identifiant, qui a une preuve Hurl, sinon une preuve d'écran). Sans --module : toutes les fonctions livrées
# (rejeu complet, dû une fois avant la recette).
#
# Fonctions rejouées : toutes celles dont l'état est « livree » dans hangar-analysis/modules/*/fonctions.jsonl, plus
# celles données par --fonction. Preuves : <preuves>/<F-…>/*.hurl (défaut : hangar-deploiement/preuves), jouées par Hurl,
# qui envoie les requêtes et vérifie les réponses ; et <preuves>/<F-…>/*.spec.ts, preuves d'écran jouées par Playwright
# dans un navigateur (outillage : <preuves>/package.json, playwright.config.ts, aide-ecrans.ts ; npm ci une fois).
# Une passe = UN conteneur Hurl pour toutes les preuves API (--jobs, défaut 1) puis UN conteneur Playwright pour toutes
# les preuves d'écran (--workers, défaut 1). En parallèle (--workers 4, --jobs 4), les preuves se gênent : elles
# changent des réglages communs de la pile (gel, sessions de l'administrateur, tâches) ; essai du 2026-12-21 sur
# TRAITEMENTS et ses dépendants : 401 et 503 qui n'apparaissent pas en série. Une preuve d'écran qui porte la ligne
# « // preuve: seule » est jouée après les autres, seule (même conteneur) : depuis le 2026-12-21, toutes celles qui touchent
# l'état commun de la pile (gel, connexion de l'administrateur, royaumes, accès invité, jetons, tâches, ordonnanceur, phases)
# la portent, ce qui permet --workers 4 sur les autres. Le résultat de
# chaque preuve est lu dans les rapports JSON de Hurl et de Playwright : une preuve absente du rapport est en défaut.
# Aucun résultat enregistré n'est cru : tout est rejoué. Variables Hurl : base, mailpit (API de Mailpit de la pile, pour lire
# un courriel envoyé), webhooks (journal du récepteur de webhooks de la pile, D-027 : GET {{webhooks}}/_appels, DELETE pour
# le vider ; HANGAR_WEBHOOKS pour les preuves d'écran ; Hangar y envoie à http://recepteur-webhooks:8080/<chemin>),
# docker_debut (premier port docker publié par la pile ; HANGAR_PORT_DOCKER_DEBUT pour les preuves
# d'écran), docker_prefixe (même début / 100 : http://127.0.0.1:{{docker_prefixe}}<deux derniers chiffres du port interne>),
# utilisateur, mot_de_passe, s3_cle et s3_secret (MinIO de la pile ; secrets, masqués), minio (API S3 du MinIO de la pile,
# depuis l'hôte : une preuve y retire un fichier stocké, [Options] aws-sigv4 et user {{s3_cle}}:{{s3_secret}}).
# Refusé : une fonction livrée sans preuve ; une preuve sans réponse attendue (« HTTP <code> ») ou sans [Asserts] ;
# une preuve d'écran sans expect( ; une preuve dont une assertion échoue. Identifiants : HANGAR_DEMO_UTILISATEUR / HANGAR_DEMO_MOT_DE_PASSE (.env),
# passés en secret (masqués dans les journaux). Preuves d'écran de connexion unique (aide-sso.ts) : HANGAR_SSO_MOT_DE_PASSE
# (HANGAR_DEMO_SSO_MOT_DE_PASSE de .env, utilisateurs fictifs du Keycloak de la pile).
# D-028 : une fonction observable seulement en tuant une instance (reprise d'une tâche, bascule) a pour preuve un fichier
# <preuves>/<F-…>/x002 qui nomme un scénario de <preuves>/exigences/X-002/ joué depuis l'hôte, par le répartiteur
# (python3 <scénario> <base> <mot de passe administrateur> <projet>, ex. reprise.py) : joué en dernier, seul, après les
# preuves d'écran, puis les deux instances doivent répondre de nouveau (120 s). Refusé : un nom hors de ce dossier.
# Même modèle (Q-TRAITEMENTS-007) pour une fonction qu'aucune opération ne déclenche (file des tâches de mise à niveau,
# remplie par une migration seulement) : un fichier <preuves>/<F-…>/scenario nomme <dossier>/<nom>.py, scénario de
# <preuves>/exigences/<dossier>/ (ex. Q-TRAITEMENTS-007/file-mise-a-niveau.py) qui prépare la pile (entrée déposée en base)
# puis observe par l'API ; joué comme les scénarios X-002 : depuis l'hôte, en dernier, un à la fois, mêmes arguments, puis les
# deux instances doivent répondre. Refusé : un nom hors de <preuves>/exigences/ ou un scénario absent.
# Code 0 : toutes les preuves passent ; 1 : la liste des preuves en défaut.
. "$(dirname "$0")/lib.sh"

PREUVES="$DEPLOIEMENT/preuves"; ANALYSE="$HANGAR_RACINE/hangar-analysis"; BASE=""; demandees=(); modules=(); ECHANTILLON=0
DEPENDANTS=1; WORKERS=1; JOBS=1
while (($#)); do
  case "$1" in
    --fonction) demandees+=("$2"); shift ;;
    --module) [[ "$2" =~ ^[A-Z0-9]{2,12}$ ]] || echec "module invalide : $2"; modules+=("$2"); shift ;;
    --echantillon) ECHANTILLON=1 ;;
    --sans-dependants) DEPENDANTS=0 ;;
    --workers) [[ "$2" =~ ^[1-9][0-9]?$ ]] || echec "--workers : un nombre de 1 à 99"; WORKERS="$2"; shift ;;
    --jobs) [[ "$2" =~ ^[1-9][0-9]?$ ]] || echec "--jobs : un nombre de 1 à 99"; JOBS="$2"; shift ;;
    --base) BASE="$2"; shift ;;
    --preuves) PREUVES="$(realpath "$2")"; shift ;;
    --analyse) ANALYSE="$(realpath "$2")"; shift ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
BASE="${BASE:-http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)}"

mapfile -t livrees < <(cat "$ANALYSE"/modules/*/fonctions.jsonl 2>/dev/null \
  | python3 -c 'import json,sys
for l in sys.stdin:
    l=l.strip()
    if l:
        o=json.loads(l)
        if o.get("etat")=="livree": print(o["id"])' | sort -u)
((ECHANTILLON == 0 || ${#modules[@]})) || echec "--echantillon demande au moins un --module"
echantillon=()
if ((${#modules[@]})); then
  for m in "${modules[@]}"; do
    printf '%s\n' "${livrees[@]}" | grep -q "^F-$m-" || [[ -d "$ANALYSE/modules/${m,,}" ]] || echec "module $m absent de l'analyse"
  done
  if ((DEPENDANTS)); then
    demandes_mod="${modules[*]}"
    mapfile -t modules < <(modules_impactes "$ANALYSE" "${modules[@]}") || true
    ((${#modules[@]})) || echec "modules dépendants introuvables (modules/MODULES.md)"
    info "modules demandés : $demandes_mod ; avec leurs dépendants : ${modules[*]}"
  fi
  motif="^F-($(IFS='|'; echo "${modules[*]}"))-"
  if ((ECHANTILLON)); then
    declare -A vu=()
    for f in "${livrees[@]}"; do
      m="${f#F-}"; m="${m%-*}"
      [[ "$f" =~ $motif || -n "${vu[$m]:-}" ]] && continue
      shopt -s nullglob; h=("$PREUVES/$f"/*.hurl); shopt -u nullglob
      ((${#h[@]})) && { vu[$m]=1; echantillon+=("$f"); }
    done
    for f in "${livrees[@]}"; do
      m="${f#F-}"; m="${m%-*}"
      [[ "$f" =~ $motif || -n "${vu[$m]:-}" ]] && continue
      vu[$m]=1; echantillon+=("$f")
    done
  fi
  mapfile -t livrees < <(printf '%s\n' "${livrees[@]}" | grep -E "$motif")
  info "rejeu limité (D-024) : modules ${modules[*]} ; échantillon des autres : ${echantillon[*]:-aucun}"
fi
mapfile -t fonctions < <(printf '%s\n' "${livrees[@]}" "${demandees[@]}" "${echantillon[@]}" | grep -v '^$' | sort -u)
info "${#livrees[@]} fonction(s) livrée(s), ${#demandees[@]} demandée(s), ${#echantillon[@]} d'échantillon ; base $BASE"
((${#fonctions[@]})) || { ok "aucune fonction à rejouer"; exit 0; }

# Dépôts docker : port de l'hôte = début de la plage publiée (multiple de 100) + deux derniers chiffres du port interne
# (18000-18099) ; une preuve docker écrit http://127.0.0.1:{{docker_prefixe}}<deux chiffres>.
debut_docker="$(valeur_env HANGAR_PORT_DOCKER_DEBUT 18000)"
webhooks="$(adresse_webhooks)"
((debut_docker % 100 == 0)) || echec "HANGAR_PORT_DOCKER_DEBUT ($debut_docker) doit être un multiple de 100 pour les preuves docker"
docker_prefixe=$((debut_docker / 100))

# 1. Contrôles de forme, sans rien jouer ; listes des preuves à jouer (chemins relatifs à <preuves>).
defauts=(); hurls=(); ecrans=(); ecrans_seuls=(); scenarios=()
for f in "${fonctions[@]}"; do
  shopt -s nullglob; ph=("$PREUVES/$f"/*.hurl); pe=("$PREUVES/$f"/*.spec.ts); shopt -u nullglob
  if [[ -f "$PREUVES/$f/x002" ]]; then
    sc="$(tr -d '[:space:]' < "$PREUVES/$f/x002")"
    if [[ "$sc" =~ ^[a-z0-9-]+\.py$ && -f "$PREUVES/exigences/X-002/$sc" ]]; then scenarios+=("$f|x002|X-002/$sc")
    else defauts+=("$f/x002 : scénario « $sc » absent de $PREUVES/exigences/X-002 (D-028)"); fi
  fi
  if [[ -f "$PREUVES/$f/scenario" ]]; then
    sc="$(tr -d '[:space:]' < "$PREUVES/$f/scenario")"
    if [[ "$sc" =~ ^[A-Z0-9][A-Z0-9-]*/[a-z0-9-]+\.py$ && -f "$PREUVES/exigences/$sc" ]]; then scenarios+=("$f|scenario|$sc")
    else defauts+=("$f/scenario : « $sc » n'est pas un scénario de $PREUVES/exigences/<dossier>/<nom>.py (Q-TRAITEMENTS-007)"); fi
  fi
  if [[ ! -f "$PREUVES/$f/x002" && ! -f "$PREUVES/$f/scenario" ]] && ((${#ph[@]} + ${#pe[@]} == 0)); then
    defauts+=("$f : aucune preuve ($PREUVES/$f/*.hurl, *.spec.ts, x002 ou scenario)"); continue
  fi
  for p in "${pe[@]}"; do
    nom="$f/$(basename "$p")"
    if ! grep -q 'expect(' "$p"; then defauts+=("$nom : preuve d'écran sans expect( (résultat non vérifié)"); continue; fi
    if grep -qE '^\s*//\s*preuve:\s*seule\b' "$p"; then ecrans_seuls+=("$nom"); else ecrans+=("$nom"); fi
  done
  for p in "${ph[@]}"; do
    nom="$f/$(basename "$p")"
    if ! grep -qE '^HTTP [0-9]{3}' "$p" || ! grep -q '^\[Asserts\]' "$p"; then
      defauts+=("$nom : preuve sans réponse attendue ou sans [Asserts] (résultat non vérifié)"); continue
    fi
    hurls+=("$nom")
  done
done
info "${#hurls[@]} preuve(s) API (Hurl, --jobs $JOBS), $((${#ecrans[@]} + ${#ecrans_seuls[@]})) preuve(s) d'écran (Playwright, --workers $WORKERS ; ${#ecrans_seuls[@]} seule(s))"

RAPPORTS="$(mktemp -d)"; chmod 777 "$RAPPORTS"
trap 'rm -rf "$RAPPORTS"' EXIT
# Lit un rapport JSON (hurl : liste de {filename, success} ; playwright : suites par fichier) et écrit, pour chaque preuve
# attendue (stdin), « ok <nom> » ou « ko <nom> » ; une preuve absente du rapport est « ko » (non jouée).
resultats() {
  python3 -I -c '
import json, sys, os
genre, rapport = sys.argv[1], sys.argv[2]
attendues = [l.strip() for l in sys.stdin if l.strip()]
etat = {}
try:
    donnees = json.load(open(rapport, encoding="utf-8"))
except (OSError, ValueError):
    donnees = None
if genre == "hurl" and isinstance(donnees, list):
    for e in donnees:
        nom = os.path.relpath(e.get("filename", ""), "/p")
        etat[nom] = etat.get(nom, True) and bool(e.get("success"))
elif genre == "ecran" and isinstance(donnees, dict):
    def specs(suite):
        for sp in suite.get("specs", []):
            yield sp
        for s in suite.get("suites", []):
            yield from specs(s)
    for s in donnees.get("suites", []):
        liste = list(specs(s))
        nom = s.get("file", "")
        etat[nom] = etat.get(nom, True) and bool(liste) and all(sp.get("ok") for sp in liste)
    for err in donnees.get("errors", []):
        fichier = (err.get("location") or {}).get("file", "")
        if fichier:
            etat[os.path.relpath(fichier, "/p")] = False
for a in attendues:
    print(("ok " if etat.get(a) else "ko ") + a)
' "$1" "$2"
}

# 2. Preuves API : un seul conteneur Hurl.
if ((${#hurls[@]})); then
  arguments=(); for h in "${hurls[@]}"; do arguments+=("/p/$h"); done
  docker run --rm --network host -u "$(id -u):$(id -g)" -v "$PREUVES:/p:ro" -v "$RAPPORTS:/r" "$IMG_HURL" --test \
    --jobs "$JOBS" --report-json /r/hurl \
    --variable "base=$BASE" --variable "mailpit=http://127.0.0.1:$(valeur_env HANGAR_PORT_MAILPIT 8025)" \
    --variable "webhooks=$webhooks" --variable "minio=http://127.0.0.1:$(valeur_env HANGAR_PORT_MINIO 9000)" \
    --variable "utilisateur=$(valeur_env HANGAR_DEMO_UTILISATEUR)" --variable "docker_debut=$debut_docker" \
    --variable "docker_prefixe=$docker_prefixe" \
    --secret "mot_de_passe=$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
    --secret "s3_cle=$(valeur_env HANGAR_S3_ACCESS_KEY)" --secret "s3_secret=$(valeur_env HANGAR_S3_SECRET_KEY)" \
    --secret "ldap_lecture=$(valeur_env HANGAR_LDAP_LECTURE_MOT_DE_PASSE)" \
    --secret "ldap_mot_de_passe=$(valeur_env HANGAR_DEMO_LDAP_MOT_DE_PASSE)" \
    "${arguments[@]}" >&2 || true
  while read -r r nom; do
    if [[ "$r" == ok ]]; then ok "$nom"; else defauts+=("$nom : rejouée, en échec"); fi
  done < <(printf '%s\n' "${hurls[@]}" | resultats hurl "$RAPPORTS/hurl/report.json")
fi

# 3. Preuves d'écran : un seul conteneur Playwright (npm ci une fois, versions figées par package-lock.json).
if ((${#ecrans[@]} + ${#ecrans_seuls[@]})); then
  if [[ ! -f "$PREUVES/package-lock.json" ]]; then
    for e in "${ecrans[@]}" "${ecrans_seuls[@]}"; do defauts+=("$e : $PREUVES/package-lock.json absent"); done
  else
    # Arguments de Playwright : des expressions sur le chemin ; le point est échappé, la fin ancrée.
    filtres() { local e; for e in "$@"; do printf ' %q' "${e//./\\.}\$"; done; }
    script='set -e; [ -d node_modules/@playwright/test ] || npm ci --no-audit --no-fund >&2; r=0'
    if ((${#ecrans[@]})); then
      script+="; PLAYWRIGHT_JSON_OUTPUT_FILE=/r/ecrans.json PLAYWRIGHT_JSON_OUTPUT_NAME=/r/ecrans.json npx playwright test --config playwright.config.ts --workers=$WORKERS --reporter=line,json$(filtres "${ecrans[@]}") || r=1"
    fi
    if ((${#ecrans_seuls[@]})); then
      script+="; PLAYWRIGHT_JSON_OUTPUT_FILE=/r/seules.json PLAYWRIGHT_JSON_OUTPUT_NAME=/r/seules.json npx playwright test --config playwright.config.ts --workers=1 --reporter=line,json$(filtres "${ecrans_seuls[@]}") || r=1"
    fi
    script+='; exit $r'
    docker run --rm --network host -u "$(id -u):$(id -g)" -e HOME=/tmp -e "BASE_URL=$BASE" \
      -e "HANGAR_PORT_DOCKER_DEBUT=$debut_docker" -e "HANGAR_WEBHOOKS=$webhooks" \
      -e "HANGAR_UTILISATEUR=$(valeur_env HANGAR_DEMO_UTILISATEUR)" -e "HANGAR_MOT_DE_PASSE=$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
      -e "HANGAR_SSO_MOT_DE_PASSE=$(valeur_env HANGAR_DEMO_SSO_MOT_DE_PASSE)" \
      -v "$PREUVES:/p" -v "$RAPPORTS:/r" -w /p "$IMG_PLAYWRIGHT" sh -c "$script" >&2 || true
    while read -r r nom; do
      if [[ "$r" == ok ]]; then ok "$nom"; else defauts+=("$nom : rejouée, en échec"); fi
    done < <({ ((${#ecrans[@]} == 0)) || printf '%s\n' "${ecrans[@]}" | resultats ecran "$RAPPORTS/ecrans.json"
               ((${#ecrans_seuls[@]} == 0)) || printf '%s\n' "${ecrans_seuls[@]}" | resultats ecran "$RAPPORTS/seules.json"; })
  fi
fi

# 4. Scénarios (D-028 : une instance tuée ; Q-TRAITEMENTS-007 : entrée déposée en base) : en dernier, un à la fois ; les deux
#    instances doivent répondre ensuite. Un scénario nommé par plusieurs fonctions (essais d'INSTALLATION : une machine
#    ou un cluster pour une dizaine de fonctions) est joué une seule fois ; son résultat vaut pour chacune.
declare -A resultat_scenario=()
for sc in "${scenarios[@]}"; do
  IFS='|' read -r f marque nom <<<"$sc"
  if [[ -n "${resultat_scenario[$nom]:-}" ]]; then
    if [[ "${resultat_scenario[$nom]}" == ok ]]; then ok "$f/$marque ($nom, déjà joué)"
    else defauts+=("$f/$marque ($nom) : rejoué, en échec"); fi
    continue
  fi
  info "$f : scénario $nom ($marque)"
  if python3 -I "$PREUVES/exigences/$nom" "$BASE" "$(valeur_env HANGAR_ADMIN_PASSWORD)" "$(projet)" >&2; then
    ok "$f/$marque ($nom)"; resultat_scenario[$nom]=ok
  else
    defauts+=("$f/$marque ($nom) : rejoué, en échec"); resultat_scenario[$nom]=ko
  fi
  for b in backend-1 backend-2; do
    attendre 120 docker exec "$(projet)-repartiteur-1" curl -sf "http://$b:8080$(valeur_env HANGAR_BACKEND_SANTE /actuator/health)" \
      || defauts+=("$f/$marque : $b ne revient pas après le scénario")
  done
done

if ((${#defauts[@]})); then for d in "${defauts[@]}"; do erreur "$d"; done; echec "${#defauts[@]} preuve(s) en défaut"; fi
ok "${#fonctions[@]} fonction(s) rejouée(s) de bout en bout"
