#!/usr/bin/env bash
# [confidentialite] Ni secret, ni identifiant hors plage, dans les fichiers ET dans l'historique à publier.
#
#   outils/confidentialite.sh [<dépôt git>…]      (défaut : les dépôts Hangar présents dans la racine, et hangar-analysis)
#
# Pour chaque dépôt, sur l'arbre de travail (fichiers suivis et non ignorés) et sur tout l'historique local :
# 1. Gitleaks (règles standard : clés, jetons, clés privées…), valeurs masquées ;
# 2. valeurs secrètes par défaut de nexus-public (SOURCES.md « Interdits ») : lues dans ../nexus-public (ou $HANGAR_NEXUS)
#    en mémoire, jamais affichées, cherchées comme mots entiers dans les fichiers et dans les commits qui les AJOUTENT
#    (un commit qui ne fait que les retirer n'en publie aucune). nexus-public absent ou valeur introuvable : échec, jamais
#    « propre » sans ce contrôle. Commits exemptés par empreinte complète : outils/confidentialite-commits.txt (D-016) ;
# 3. courriels hors de la plage fictive (PROJET.md § 4 : example.org/.com/.net, et les noms réservés .test, .invalid,
#    .localhost, .example) ; exceptions : outils/confidentialite-permis.txt.
# N'affiche que le dépôt, le fichier, la ligne (ou le commit) et le type ; jamais la valeur.
# Code 0 : propre ; 1 : au moins une trouvaille.
. "$(dirname "$0")/lib.sh"

depots=("$@")
if ((${#depots[@]} == 0)); then
  for d in hangar-analysis "${DEPOTS_APPLICATION[@]}"; do [[ -d "$HANGAR_RACINE/$d/.git" ]] && depots+=("$HANGAR_RACINE/$d"); done
  [[ " ${depots[*]} " == *" $DEPLOIEMENT "* ]] || depots+=("$DEPLOIEMENT")
fi
PERMIS="$OUTILS/confidentialite-permis.txt"
EXEMPTES="$OUTILS/confidentialite-commits.txt"
NEXUS="${HANGAR_NEXUS:-$HANGAR_RACINE/nexus-public}"
trouvailles=0
# Rapport Gitleaks (JSON, valeurs masquées) -> « fichier:ligne : règle » ; jamais la valeur.
lire_gitleaks() {
  python3 -c '
import json, sys
avec_commit = len(sys.argv) > 1
for f in json.loads(sys.stdin.read() or "[]"):
    c = " (commit %s)" % f["Commit"][:10] if avec_commit else ""
    print("%s:%s%s : %s" % (f["File"], f["StartLine"], c, f["RuleID"]))' "$@"
}
trouve() { erreur "$*"; trouvailles=$((trouvailles + 1)); }

# Valeurs interdites de nexus-public (fichier:lignes de SOURCES.md « Interdits »), gardées en mémoire seulement.
INTERDITS=(
  "public/common/components/nexus-crypto/src/main/java/org/sonatype/nexus/crypto/secrets/EncryptDecryptService.java:36"
  "public/common/components/nexus-datastore-mybatis/src/main/java/org/sonatype/nexus/datastore/mybatis/MyBatisCipher.java:57,59"
  "public/common/components/nexus-crypto/src/main/java/org/sonatype/nexus/crypto/secrets/internal/SecretsServiceImpl.java:73"
  "public/common/components/nexus-crypto/src/main/java/org/sonatype/nexus/crypto/secrets/internal/SecretsServiceImpl.java:112,114"
  "public/common/components/nexus-core/src/main/java/org/sonatype/nexus/internal/security/apikey/task/ReEncryptPrincipalsTask.java:101,103"
  "public/common/components/nexus-core/src/main/java/org/sonatype/nexus/internal/security/apikey/DefaultApiKeyFactory.java:56"
  "public/selfhosted/components/nexus-self-hosted/src/main/java/org/sonatype/nexus/security/config/AdminPasswordSourceImpl.java:33"
)
valeurs=()
# Sans nexus-public, le contrôle des valeurs interdites est impossible : on refuse plutôt que de conclure « propre ».
[[ -d "$NEXUS" ]] || echec "nexus-public introuvable ($NEXUS) : valeurs interdites non contrôlables ; donner HANGAR_NEXUS=<chemin de nexus-public>"
for ref in "${INTERDITS[@]}"; do
  f="$NEXUS/${ref%%:*}"; l="${ref##*:}"
  [[ -f "$f" ]] || echec "fichier d'une valeur interdite introuvable dans nexus-public : ${ref%%:*} (mauvaise version de $NEXUS ?)"
  n=0
  while IFS= read -r v; do [[ ${#v} -ge 6 ]] && { valeurs+=("$v"); n=$((n + 1)); }; done \
    < <(sed -n "${l}p" "$f" | grep -oE '"[^"]{6,}"' | tr -d '"' | sed -E 's/^\$\{[^:}]*:([^}]*)\}$/\1/')
  ((n)) || echec "aucune valeur interdite lue à ${ref} (nexus-public a changé ?)"
done
mapfile -t valeurs < <(printf '%s\n' "${valeurs[@]}" | sort -u)
info "${#valeurs[@]} valeur(s) interdite(s) de nexus-public chargée(s) (non affichées)"
# Commits exemptés (empreinte complète de 40 caractères, une par ligne, suivie de sa raison).
exemptes=" $(grep -oE '^[0-9a-f]{40}' "$EXEMPTES" 2>/dev/null | paste -sd' ' || true) "

for depot in "${depots[@]}"; do
  depot="$(realpath "$depot")"; nomd="$(basename "$depot")"
  [[ -d "$depot/.git" ]] || { trouve "$nomd : pas un dépôt git"; continue; }
  info "$nomd"
  # 1. Gitleaks : historique, puis arbre de travail.
  if git -C "$depot" rev-parse -q --verify HEAD >/dev/null; then
    rapport="$(docker run --rm -u "$(id -u):$(id -g)" -v "$depot:/r:ro" "$IMG_GITLEAKS" git /r -i /r --no-banner --redact \
      --report-format json --report-path /dev/stdout --exit-code 0 2>/dev/null || echo '[]')"
    while IFS= read -r t; do [[ -n "$t" ]] && trouve "$nomd : historique : $t"; done < <(lire_gitleaks commit <<<"$rapport")
  fi
  liste="$(mktemp)"; git -C "$depot" ls-files -z --cached --others --exclude-standard > "$liste"
  # Faux positifs relus : .gitleaksignore à la racine du dépôt (empreintes Gitleaks, chacune avec sa raison), lu par -i.
  # Arbre de travail : copie des seuls fichiers à publier (suivis et nouveaux non ignorés), analysée par Gitleaks.
  copie="$(mktemp -d)"
  (cd "$depot" && xargs -0 -r -a "$liste" cp --parents -t "$copie" -- 2>/dev/null || true)
  rapport="$(docker run --rm -u "$(id -u):$(id -g)" -v "$copie:/r:ro" "$IMG_GITLEAKS" dir /r -i /r --no-banner --redact \
    --report-format json --report-path /dev/stdout --exit-code 0 2>/dev/null || echo '[]')"
  rm -rf "$copie"
  while IFS= read -r t; do [[ -n "$t" ]] && trouve "$nomd : fichier : ${t#/r/}"; done < <(lire_gitleaks <<<"$rapport")
  # 2. Valeurs interdites de nexus-public (fichiers puis historique) : noms seulement.
  for v in "${valeurs[@]}"; do
    while IFS= read -r f; do [[ -n "$f" ]] && trouve "$nomd : $f : valeur secrète par défaut de nexus-public"; done \
      < <(cd "$depot" && xargs -0 -a "$liste" grep -lIwF -e "$v" -- 2>/dev/null || true)
    # Mot entier seulement : une valeur courte faite de lettres est aussi le début de mots courants (faux positifs).
    vre="(^|[^[:alnum:]_])$(sed -E 's/[][\.^$*+?(){}|\/]/\\&/g' <<<"$v")([^[:alnum:]_]|$)"
    if git -C "$depot" rev-parse -q --verify HEAD >/dev/null; then
      while IFS= read -r c; do
        [[ -n "$c" ]] || continue
        # Le commit ajoute-t-il la valeur (ligne « + ») ? Un commit qui la retire seulement n'en publie pas.
        git -C "$depot" show --format= --no-color --no-ext-diff -U0 "$c" 2>/dev/null | grep -E '^\+' | grep -E "$vre" >/dev/null || continue  # pas de -q : avec pipefail, SIGPIPE ferait échouer le test
        if [[ "$exemptes" == *" $c "* ]]; then
          info "$nomd : commit ${c:0:10} exempté par son empreinte ($(basename "$EXEMPTES"))"; continue
        fi
        trouve "$nomd : commit ${c:0:10} : valeur secrète par défaut de nexus-public"
      done < <(git -C "$depot" log --all --format=%H --pickaxe-regex -S "$vre" 2>/dev/null || true)
    fi
  done
  # 3. Courriels hors plage (arbre de travail, puis toutes les versions de l'historique).
  permis_re="$(grep -vE '^\s*(#|$)' "$PERMIS" 2>/dev/null | paste -sd'|' || true)"
  hors_plage() {
    # Sans égard à la casse : un nom de domaine n'en a pas (@Charts.Example.org est dans la plage).
    grep -viE '@([A-Za-z0-9-]+\.)*(example\.(org|com|net)|test|invalid|localhost|example)([^A-Za-z0-9.-]|$)' \
      | { if [[ -n "$permis_re" ]]; then grep -vE "$permis_re"; else cat; fi; }
  }
  motif='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
  while IFS= read -r t; do
    [[ -n "$t" ]] && trouve "$nomd : ${t%%:*}:$(cut -d: -f2 <<<"$t") : courriel hors de la plage fictive"
  done < <(cd "$depot" && xargs -0 -a "$liste" grep -HnIoE "$motif" -- 2>/dev/null | hors_plage || true)
  if git -C "$depot" rev-parse -q --verify HEAD >/dev/null; then
    while IFS= read -r t; do
      [[ -n "$t" ]] && trouve "$nomd : commit $(cut -c1-10 <<<"$t") $(cut -d: -f2 <<<"$t"):$(cut -d: -f3 <<<"$t") : courriel hors de la plage fictive"
    done < <(git -C "$depot" rev-list --all | xargs -r git -C "$depot" grep -nIoE "$motif" 2>/dev/null | hors_plage | sort -u -t: -k2,3 || true)
  fi
  rm -f "$liste"
done

if ((trouvailles)); then echec "$trouvailles trouvaille(s) : rien ne se publie tant qu'elles restent"; fi
ok "${#depots[@]} dépôt(s) propres (fichiers et historique)"
