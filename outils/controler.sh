#!/usr/bin/env bash
# [controler] Un composant compile, ses tests passent, il respecte le contrat, le style et le vocabulaire.
#
#   outils/controler.sh <backend|frontend|contrats|deploiement|site|tout> [<dossier>] [--module <M>]… [--sans-dependants]
#
# --module M (D-024, D-025 ; répétable) : seulement les tests du module M et des modules qui dépendent de M (colonne
# « Dépend de » de hangar-analysis/modules/MODULES.md ; --sans-dependants : M seul). Backend : les classes de test des
# paquets net.espix.hangar.<m> de ces modules, plus net.espix.hangar.raccords (essais entre modules), par -Dtest
# (compilation et contrôles de verify inchangés). Frontend : seul le projet racine (design-system/ et prototype/ ne
# sont pas ceux d'un module), avec tous ses contrôles et construction, mais les tests unitaires limités (ng test --include)
# à src/app/features/<m>/ (COQUILLE : core, shell, pages, shared, features/session et src/app/*.spec.ts) ; aucun dossier
# pour ces modules : tous les tests. Contrats et deploiement : contrôlés en entier (rapides). Sans --module : tout.
# Défaut du dossier : <racine>/hangar-<composant> (deploiement : ce dépôt). Dans Docker uniquement.
# - vocabulaire (tous) : aucun mot de outils/mots-interdits.txt dans ce que l'écran affiche ;
# - textes de l'origine (D-019) : aucun texte des fichiers de traduction (frontend, src/i18n/*.json), des messages du
#   serveur (backend, src/main/java/**/*.java) ni des contrats (contrats, *.yaml) identique à un texte de nexus-public (outils/textes-origine.py, image python ; nexus-public : $HANGAR_NEXUS, sinon le premier
#   nexus-public trouvé en remontant depuis ce dépôt ; introuvable : échec, jamais « conforme » sans comparaison) ;
# - contrats : outils/verifier-contrat.sh ;
# - backend : outils/tester.sh du serveur s'il existe (PostgreSQL et MinIO de test, mvn verify), sinon ./mvnw -B verify
#   (maven:3-eclipse-temurin-25 ; compile, tests, style et conformité au contrat que le projet branche sur verify) ;
# - frontend : pour design-system/, prototype/ et la racine : npm ci, puis le script « check » (ou « controle ») du
#   package.json s'il existe, sinon lint, test et build (node:22). Le tout tourne sur une COPIE du dépôt (fichiers suivis
#   et nouveaux non ignorés, dans .etat/) : le dépôt contrôlé n'est jamais modifié ; un fichier suivi que la construction
#   régénère autrement (prototype/dist/index.html…) est un défaut « pas à jour », comparé et non réécrit ;
# - deploiement : shellcheck, docker compose config, nginx -t, isolement statique, tests/*.sh ;
# - site (hangar-site, RG-AIDE-016, RG-INSTALLATION-037) : sur une copie, npm ci puis « npm run check » (node:22) : copies
#   du chart, de l'installeur et du design system identiques à leurs sources (ce dépôt et hangar-frontend, en lecture
#   seule : HANGAR_SITE_STRICT=1), construction et contrôle des liens ; puis les tests Playwright du site (réseau coupé
#   sauf 127.0.0.1, sur un port libre). « tout » le contrôle quand <racine>/hangar-site existe.
# Le dossier peut être relatif : il est rendu absolu (le script se lance de n'importe quel dossier).
# Code 0 : tout passe ; 1 : la première étape en défaut est nommée.
. "$(dirname "$0")/lib.sh"

composant=""; dossier=""; demandes=(); DEPENDANTS=1; MODULES=()
while (($#)); do
  case "$1" in
    --module) [[ "${2:-}" =~ ^[A-Z0-9]{2,12}$ ]] || echec "module invalide : ${2:-}"; demandes+=("$2"); shift ;;
    --sans-dependants) DEPENDANTS=0 ;;
    -*) echec "option inconnue : $1" ;;
    *) if [[ -z "$composant" ]]; then composant="$1"; elif [[ -z "$dossier" ]]; then dossier="$1"; else echec "argument en trop : $1"; fi ;;
  esac
  shift
done
if ((${#demandes[@]})); then
  if ((DEPENDANTS)); then
    mapfile -t MODULES < <(modules_impactes "$HANGAR_RACINE/hangar-analysis" "${demandes[@]}") || true
    ((${#MODULES[@]})) || echec "modules introuvables dans hangar-analysis/modules/MODULES.md : ${demandes[*]}"
  else
    modules_impactes "$HANGAR_RACINE/hangar-analysis" "${demandes[@]}" >/dev/null || echec "module(s) inconnu(s) : ${demandes[*]}"
    MODULES=("${demandes[@]}")
  fi
  info "contrôle limité (D-025) : ${demandes[*]} ; avec les dépendants : ${MODULES[*]}"
fi

# Classes de test du serveur pour les modules retenus (surefire -Dtest) : paquets net.espix.hangar.<m>, plus raccords.
# Motif sans la racine du paquet (D-042) : une branche d'avant le renommage garde ses tests filtrés, au lieu d'aucun.
tests_backend() {
  local m motifs=()
  for m in "${MODULES[@]}" RACCORDS; do motifs+=("**/hangar/${m,,}/**/*Test"); done
  (IFS=,; printf '%s' "${motifs[*]}")
}
# Dossiers des tests unitaires des écrans pour les modules retenus (ng test --include), relatifs au projet racine.
tests_frontend() {
  local d="$1" m inclus=()
  for m in "${MODULES[@]}"; do
    if [[ "$m" == COQUILLE ]]; then
      inclus+=(src/app/core src/app/shell src/app/pages src/app/shared src/app/features/session "src/app/*.spec.ts")
    elif [[ -d "$d/src/app/features/${m,,}" ]]; then
      inclus+=("src/app/features/${m,,}")
    fi
  done
  # Entre apostrophes : le shell du conteneur ne doit pas développer les motifs.
  local i; for i in "${inclus[@]}"; do [[ "$i" == *.ts ]] || i="$i/**/*.spec.ts"; printf " --include='%s'" "$i"; done
}

if [[ -n "$dossier" ]]; then
  [[ -d "$dossier" ]] || echec "dossier introuvable : $dossier"
  dossier="$(realpath "$dossier")"
fi
uidgid="$(id -u):$(id -g)"
COPIES=()
nettoyer_copies() { local c; for c in "${COPIES[@]}"; do rm -rf "$c"; done; }
trap nettoyer_copies EXIT

vocabulaire() {
  local d="$1" mots motif t n=0
  mots="$(grep -vE '^\s*(#|$)' "$OUTILS/mots-interdits.txt" | paste -sd'|')"
  motif="(^|[^[:alnum:]_])($mots)([^[:alnum:]_]|$)"
  while IFS= read -r t; do
    [[ -z "$t" ]] && continue
    erreur "mot interdit à l'écran : ${t#"$d"/}"; n=$((n + 1))
  done < <(find "$d" \( -name node_modules -o -name .git -o -name dist -o -name build -o -name target -o -name .angular \) -prune -o \
      -type f \( -path '*/src/*' -o -path '*/i18n/*' \) \
      \( -name '*.html' -o -path '*/i18n/*.json' -o -name 'messages*.properties' -o -name '*.xlf' \) -print0 \
    | xargs -0 -r grep -HnoiE "$motif" 2>/dev/null | cut -d: -f1-3 || true)
  # Messages d'erreur des contrats (detail, title, message).
  if [[ -f "$d/commun.yaml" ]]; then
    while IFS= read -r t; do
      [[ -z "$t" ]] && continue
      erreur "mot interdit dans un message du contrat : ${t#"$d"/}"; n=$((n + 1))
    done < <(grep -HnoiE "^\s*(detail|title|message|summary):.*$motif" "$d"/*.yaml 2>/dev/null | cut -d: -f1-2 || true)
  fi
  ((n == 0)) || return 1
  ok "vocabulaire : aucun mot interdit"
}

# D-019 : les textes de l'écran sont reformulés, jamais recopiés de nexus-public.
textes_origine() {
  local d="$1" nexus="${HANGAR_NEXUS:-}" r f fichiers=()
  if [[ -z "$nexus" ]]; then
    r="$DEPLOIEMENT"
    for _ in 1 2 3 4 5; do r="$(dirname "$r")"; [[ -d "$r/nexus-public/public" ]] && { nexus="$r/nexus-public"; break; }; done
  fi
  [[ -n "$nexus" && -d "$nexus/public" ]] || { erreur "nexus-public introuvable (HANGAR_NEXUS) : textes de l'écran non comparés (D-019)"; return 1; }
  # Les messages du serveur et ceux du contrat s'affichent tels quels à l'écran : comparés comme les traductions.
  shopt -s nullglob; for f in "$d"/src/i18n/*.json "$d"/*.yaml; do fichiers+=("/d/${f#"$d"/}"); done; shopt -u nullglob
  if [[ -d "$d/src/main/java" ]]; then
    while IFS= read -r f; do fichiers+=("/d/${f#"$d"/}"); done < <(find "$d/src/main/java" -name '*.java' | sort)
  fi
  ((${#fichiers[@]})) || { ok "textes de l'origine : aucun texte à comparer"; return 0; }
  docker run --rm -u "$uidgid" -v "$nexus:/nexus:ro" -v "$d:/d:ro" -v "$OUTILS:/o:ro" "$IMG_PYTHON" \
    python -I /o/textes-origine.py /nexus "${fichiers[@]}" --permis /o/textes-origine-permis.txt \
    || { erreur "texte(s) identique(s) à nexus-public : à reformuler (D-019)"; return 1; }
  ok "textes de l'origine : aucun texte recopié (D-019)"
}

controler_un() {
  local c="$1" d="$2"
  [[ -d "$d" ]] || echec "$c : dossier introuvable : $d"
  info "contrôle de $c ($d)"
  vocabulaire "$d" || echec "$c : vocabulaire"
  case "$c" in
    contrats)
      textes_origine "$d" || echec "$c : textes de l'origine (D-019)"
      "$OUTILS/verifier-contrat.sh" --contrats "$d" || echec "$c : contrat" ;;
    backend)
      [[ -f "$d/pom.xml" ]] || echec "$c : pas de pom.xml dans $d"
      textes_origine "$d" || echec "$c : textes de l'origine (D-019)"
      # Le serveur fournit sa propre commande de contrôle (PostgreSQL et MinIO de test, mvn verify, nettoyage).
      local maven=(verify)
      if ((${#MODULES[@]})); then
        maven+=("-Dtest=$(tests_backend)" -Dsurefire.failIfNoSpecifiedTests=false)
        info "$c : tests limités à ${maven[1]#-Dtest=}"
      fi
      if [[ -x "$d/outils/tester.sh" ]]; then
        HANGAR_TEST_PROJET="${HANGAR_TEST_PROJET:-controle-backend}" "$d/outils/tester.sh" "${maven[@]}" \
          || echec "$c : compilation, tests ou contrôles Maven en échec (outils/tester.sh)"
        ok "$c contrôlé"; return 0
      fi
      local mvn="mvn"; [[ -x "$d/mvnw" ]] && mvn="./mvnw"
      mkdir -p "$DEPLOIEMENT/.etat/cache-m2"
      docker run --rm -u "$uidgid" -e HOME=/tmp -e MAVEN_CONFIG=/tmp/.m2 -v "$DEPLOIEMENT/.etat/cache-m2:/tmp/.m2" \
        -v "$d:/src" -w /src "$IMG_MAVEN" $mvn -B -ntp -Dmaven.repo.local=/tmp/.m2/repository "${maven[@]}" \
        || echec "$c : compilation, tests ou contrôles Maven en échec" ;;
    frontend)
      [[ -f "$d/package.json" ]] || echec "$c : pas de package.json dans $d"
      textes_origine "$d" || echec "$c : textes de l'origine (D-019)"
      mkdir -p "$DEPLOIEMENT/.etat/cache-npm"
      local script sous copie liste f differents=()
      # Copie de travail : fichiers suivis et nouveaux non ignorés (comme ce qui serait commité).
      # Un dossier par contrôle : deux contrôles en même temps ne se gênent pas ; supprimé en sortant.
      mkdir -p "$DEPLOIEMENT/.etat"; copie="$(mktemp -d "$DEPLOIEMENT/.etat/controle-frontend.XXXXXX")"
      COPIES+=("$copie")
      liste="$(mktemp)"
      if git -C "$d" rev-parse --git-dir >/dev/null 2>&1; then
        git -C "$d" ls-files -z --cached --others --exclude-standard > "$liste"
        (cd "$d" && xargs -0 -r -a "$liste" cp -a --parents -t "$copie" -- 2>/dev/null || true)
      else
        (cd "$d" && find . \( -name node_modules -o -name .angular -o -name .git \) -prune -o -type f -print0 > "$liste")
        (cd "$d" && xargs -0 -r -a "$liste" cp -a --parents -t "$copie" --)
      fi
      # Chaque projet npm du dépôt (racine, design-system/, prototype/) : son script « check » (ou « controle ») s'il
      # existe, sinon lint, test et build.
      script='npm ci --no-audit --no-fund && if npm run | grep -qE "^  check$"; then npm run check; '
      script+='elif npm run | grep -qE "^  controle$"; then npm run controle; else '
      script+='npm run lint --if-present && npm test --if-present -- --watch=false && npm run build; fi'
      local projets=(design-system prototype .) limite=""
      if ((${#MODULES[@]})); then
        projets=(.)
        limite="$(tests_frontend "$d")"
        if [[ -n "$limite" ]] && grep -qE '"check": *"[^"]*ng test --watch=false"' "$d/package.json"; then
          # Le script « check » finit par « ng test --watch=false » : les arguments ajoutés vont à ng test.
          script="${script/npm run check;/npm run check --$limite;}"
          info "$c : projet racine seul ; tests unitaires limités :$limite"
        else
          info "$c : projet racine seul ; tous ses tests unitaires (aucun dossier propre à ${MODULES[*]}, ou « check » sans ng test final)"
        fi
      fi
      for sous in "${projets[@]}"; do
        [[ -f "$d/$sous/package.json" ]] || continue
        info "$c : projet $sous"
        docker run --rm -u "$uidgid" -e HOME=/tmp -e CI=true -e NG_CLI_ANALYTICS=false -e npm_config_cache=/cache \
          -v "$DEPLOIEMENT/.etat/cache-npm:/cache" -v "$copie:/src" -w "/src/$sous" "$IMG_NODE" sh -c "$script" \
          || { rm -f "$liste"; echec "$c ($sous) : installation, contrôles, tests ou construction en échec"; }
      done
      # Comparer (jamais écrire) : un fichier du dépôt que la construction a changé n'est pas à jour.
      while IFS= read -r -d '' f; do
        [[ -f "$d/$f" ]] || continue
        if [[ ! -f "$copie/$f" ]] || ! cmp -s "$d/$f" "$copie/$f"; then differents+=("$f"); fi
      done < "$liste"
      rm -f "$liste"
      if ((${#differents[@]})); then
        for f in "${differents[@]}"; do erreur "fichier du dépôt pas à jour (la construction le régénère autrement) : $f"; done
        echec "$c : ${#differents[@]} fichier(s) généré(s) pas à jour ; régénérer et committer (le dépôt n'a pas été modifié)"
      fi
      ok "$c : aucun fichier du dépôt modifié par la construction" ;;
    deploiement)
      # Liste des scripts faite dans le dépôt contrôlé (et non par le shell appelant, depuis son dossier courant).
      local scripts=()
      mapfile -t scripts < <(cd "$d" && find outils tests -maxdepth 1 -name '*.sh' -type f 2>/dev/null | sort)
      ((${#scripts[@]})) || echec "$c : aucun script outils/*.sh ni tests/*.sh dans $d"
      docker run --rm -v "$d:/m:ro" -w /m "$IMG_SHELLCHECK" -x -S warning "${scripts[@]}" || echec "$c : shellcheck"
      ok "shellcheck"
      local envf="$d/.env.example"
      HANGAR_PROJET=controle docker compose --project-directory "$d" -f "$d/docker-compose.yml" --env-file "$envf" config -q \
        || echec "$c : docker compose config"
      ok "docker compose config"
      local t r=0
      for t in "$d"/tests/*.sh; do
        [[ -f "$t" ]] || continue
        if bash "$t"; then ok "test $(basename "$t")"; else erreur "test $(basename "$t") en échec"; r=1; fi
      done
      ((r == 0)) || echec "$c : test(s) rouge(s)" ;;
    site)
      [[ -f "$d/package.json" ]] || echec "$c : pas de package.json dans $d"
      local fe="$HANGAR_RACINE/hangar-frontend" copie liste port
      [[ -f "$fe/design-system/tokens/tokens.css" ]] || echec "$c : hangar-frontend introuvable ($fe) : le site prend son design system"
      mkdir -p "$DEPLOIEMENT/.etat/cache-npm"; copie="$(mktemp -d "$DEPLOIEMENT/.etat/controle-site.XXXXXX")"
      COPIES+=("$copie")
      liste="$(mktemp)"
      git -C "$d" ls-files -z --cached --others --exclude-standard > "$liste"
      (cd "$d" && xargs -0 -r -a "$liste" cp -a --parents -t "$copie" -- 2>/dev/null || true)
      rm -f "$liste"
      port="$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
      docker run --rm -u "$uidgid" -e HOME=/tmp -e CI=true -e npm_config_cache=/cache -e ASTRO_TELEMETRY_DISABLED=1 \
        -e HANGAR_SITE_STRICT=1 -e HANGAR_DEPLOIEMENT_DIR=/sources/hangar-deploiement -e HANGAR_FRONTEND_DIR=/sources/hangar-frontend \
        -e HANGAR_SITE_URL="http://127.0.0.1:$port" \
        -v "$DEPLOIEMENT/.etat/cache-npm:/cache" -v "$copie:/src" -v "$DEPLOIEMENT:/sources/hangar-deploiement:ro" \
        -v "$fe:/sources/hangar-frontend:ro" -w /src "$IMG_NODE" \
        sh -c 'git config --global --add safe.directory "*" && npm ci --no-audit --no-fund && npm run check' \
        || echec "$c : copies pas à jour (npm run sync), construction ou contrôle du site en échec"
      ok "$c : copies à jour, construction et liens"
      docker run --rm --network host -u "$uidgid" -e HOME=/tmp -e CI=true -e HANGAR_SITE_PORT="$port" -v "$copie:/site" -w /site \
        "$IMG_PLAYWRIGHT" npx playwright test || echec "$c : tests Playwright en échec"
      ok "$c : tests Playwright" ;;
    *) echec "composant inconnu : $c (backend|frontend|contrats|deploiement|site|tout)" ;;
  esac
  ok "$c contrôlé"
}

case "$composant" in
  tout)
    for c in contrats backend frontend; do controler_un "$c" "$HANGAR_RACINE/hangar-$c"; done
    controler_un deploiement "$DEPLOIEMENT"
    if [[ -d "$HANGAR_RACINE/hangar-site" ]]; then controler_un site "$HANGAR_RACINE/hangar-site"; fi ;;
  deploiement) controler_un deploiement "${dossier:-$DEPLOIEMENT}" ;;
  site) controler_un site "${dossier:-$HANGAR_RACINE/hangar-site}" ;;
  backend|frontend|contrats) controler_un "$composant" "${dossier:-$HANGAR_RACINE/hangar-$composant}" ;;
  *) echec "usage : controler.sh <backend|frontend|contrats|deploiement|site|tout> [<dossier>] [--module M]… [--sans-dependants]" ;;
esac
