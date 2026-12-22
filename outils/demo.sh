#!/usr/bin/env bash
# [demo] La démonstration : des données fictives complètes, créées PAR L'APPLICATION ELLE-MÊME (son API), recréées si
# elles sont périmées.
#
#   outils/demo.sh [--scenario <fichier>] [--base <url>] [--forcer] [--verifier-seulement]
#
# 1. contrôle la plage fictive de tout le scénario (PROJET.md § 4) : courriels en @example.org/.com/.net, coordonnées
#    sous com.example / org.example, adresses vers example.*, localhost ou le récepteur de webhooks de la pile (D-027) ; un identifiant hors plage refuse tout ;
# 2. périmée si le scénario a changé, si la base a été recréée, si le setup initial n'est pas fini, ou si le contrôle du
#    scénario échoue : alors le setup est passé s'il le faut (X-014, D-032 : bloc « setup » du scénario, joué dans la
#    session ouverte par le jeton HANGAR_SETUP_TOKEN de .env ; les étapes que l'installation n'offre pas sont sautées), puis
#    chaque étape est rejouée par l'API (« deja » : codes qui disent que la donnée existe déjà, acceptés) ;
# 3. écrit le tampon .etat/demo/<projet>.json.
# Code 0 : démonstration à jour ; 1 : la cause (identifiant hors plage, étape refusée par l'application…).
. "$(dirname "$0")/lib.sh"

SCENARIO="$OUTILS/demo/scenario.json"; BASE=""; FORCER=0; VERIF=0
while (($#)); do
  case "$1" in
    --scenario) SCENARIO="$(realpath "$2")"; shift ;;
    --base) BASE="$2"; shift ;;
    --forcer) FORCER=1 ;;
    --verifier-seulement) VERIF=1 ;;
    *) echec "option inconnue : $1" ;;
  esac
  shift
done
[[ -f "$SCENARIO" ]] || echec "scénario introuvable : $SCENARIO"
BASE="${BASE:-http://127.0.0.1:$(valeur_env HANGAR_PORT_HTTP 8080)}"
p="$(projet)"
ETAT="$DEPLOIEMENT/.etat/demo"; mkdir -p "$ETAT"
volume_cree="$(docker volume inspect -f '{{.CreatedAt}}' "${p}_postgres" 2>/dev/null || echo aucun)"

# Annuaire de démonstration (SECURITE, F-SECURITE-032 à 042) dans l'OpenLDAP de la pile (D-003), avant les étapes : branche
# de outils/demo/ldap-demo.ldif, compte de lecture cn=readonly avec un droit de lecture sur tout l'annuaire (règle d'accès
# ajoutée une fois, par ldapi dans le conteneur), mots de passe de .env (HANGAR_LDAP_LECTURE_MOT_DE_PASSE,
# HANGAR_DEMO_LDAP_MOT_DE_PASSE), jamais affichés ni écrits dans un dépôt. Rejouable : une entrée déjà là est gardée.
annuaire_demo() {
  local ldif="$OUTILS/demo/ldap-demo.ldif" base
  [[ -f "$ldif" ]] || return 0
  if ! compose ps --status running --services 2>/dev/null | grep -qx openldap; then
    info "annuaire : OpenLDAP ne tourne pas dans la pile $(projet), rien chargé"; return 0
  fi
  base="dc=$(valeur_env HANGAR_LDAP_DOMAIN example.org | sed 's/\./,dc=/g')"
  [[ "$base" == "dc=example,dc=org" ]] || { erreur "annuaire : $ldif suppose le domaine example.org (HANGAR_LDAP_DOMAIN)"; return 1; }
  compose exec -T -e "A=$(valeur_env HANGAR_LDAP_ADMIN_PASSWORD)" -e "L=$(valeur_env HANGAR_LDAP_LECTURE_MOT_DE_PASSE)" \
    -e "U=$(valeur_env HANGAR_DEMO_LDAP_MOT_DE_PASSE)" -e "LDIF=$(cat "$ldif")" openldap sh -c '
    set -e
    B=dc=example,dc=org; H=ldap://127.0.0.1:389
    { printf "%s\n\n" "$LDIF"; printf "dn: cn=readonly,%s\nobjectClass: simpleSecurityObject\nobjectClass: organizationalRole\ncn: readonly\nuserPassword: %s\n" "$B" "$L"; } \
      | ldapadd -c -x -H "$H" -D "cn=admin,$B" -w "$A" >/dev/null 2>&1 || true
    for dn in "cn=readonly,$B:$L" "uid=ldapuser,ou=people,$B:$U" "uid=ldapdan,ou=people,$B:$U"; do
      ldappasswd -x -H "$H" -D "cn=admin,$B" -w "$A" -s "${dn#*:}" "${dn%%:*}" >/dev/null
    done
    if ! ldapsearch -Q -LLL -Y EXTERNAL -H ldapi:/// -b "olcDatabase={1}mdb,cn=config" olcAccess 2>/dev/null | tr -d "\n " \
        | grep -q "dn.exact=\"cn=readonly,$B\"read"; then
      printf "dn: olcDatabase={1}mdb,cn=config\nchangetype: modify\nadd: olcAccess\nolcAccess: {0}to * by dn.exact=\"cn=readonly,%s\" read by * break\n" "$B" \
        | ldapmodify -Q -Y EXTERNAL -H ldapi:/// >/dev/null
    fi
    ldapsearch -x -H "$H" -D "cn=readonly,$B" -w "$L" -b "ou=groups,$B" -LLL "(cn=ldap-developers)" cn | grep -q "^cn: ldap-developers"
  ' || { erreur "annuaire : chargement de $ldif dans OpenLDAP refusé"; return 1; }
  ok "annuaire de démonstration chargé dans OpenLDAP (ldapuser, ldapdan, ldap-developers, ldap-operators, cn=readonly)"
}
((VERIF)) || annuaire_demo || exit 1

# Jeton du setup (X-014, RG-ADMIN-103) : HANGAR_SETUP_TOKEN de l'environnement ou de .env (tiré par installer.sh) ; sinon
# (pile dont le .env n'en a pas) le dernier qu'un serveur a écrit dans ses journaux. Lu seulement, jamais affiché.
jeton_setup() {
  local j; j="$(valeur_env HANGAR_SETUP_TOKEN)"
  [[ -n "$j" ]] || j="$(compose logs --no-color --no-log-prefix backend-1 backend-2 2>/dev/null \
    | grep -o 'enter the setup token: [^[:space:]]*' | tail -1 | sed 's/^enter the setup token: //')" || true
  printf '%s' "$j"
}

HANGAR_DEMO_U="$(valeur_env HANGAR_DEMO_UTILISATEUR)" HANGAR_DEMO_M="$(valeur_env HANGAR_DEMO_MOT_DE_PASSE)" \
HANGAR_SETUP_TOKEN="$( ((VERIF)) || jeton_setup)" HANGAR_DEMO_ADRESSE_PUBLIQUE="$(valeur_env HANGAR_DEMO_ADRESSE_PUBLIQUE)" \
HANGAR_DEMO_LDAP_LECTURE_MDP="$(valeur_env HANGAR_LDAP_LECTURE_MOT_DE_PASSE)" \
HANGAR_KEYCLOAK_CLIENT_SECRET="$(valeur_env HANGAR_KEYCLOAK_CLIENT_SECRET essai-local-keycloak-client)" \
HANGAR_KEYCLOAK_PORT="$(valeur_env HANGAR_PORT_KEYCLOAK 8180)" \
python3 - "$SCENARIO" "$BASE" "$ETAT/$p.json" "$volume_cree" "$FORCER" "$VERIF" <<'PY'
import base64, hashlib, http.cookiejar, json, os, re, sys, urllib.request, urllib.error
scenario, base, tampon, volume, forcer, verif = sys.argv[1], sys.argv[2].rstrip("/"), sys.argv[3], sys.argv[4], sys.argv[5] == "1", sys.argv[6] == "1"
def dire(m): print(f"[demo] {m}", file=sys.stderr)
brut = open(scenario, "rb").read()
sc = json.loads(brut)

# 1. Plage fictive
DOMAINES = re.compile(r"(^|\.)example\.(org|com|net)$")
# Services internes de la pile (réseau « interne », aucune sortie) : récepteur de webhooks (D-027), Keycloak, serveur TLS
# d'essai (Q-COQUILLE-009).
SERVICES_PILE = ("recepteur-webhooks", "keycloak", "serveur-tls")
fautes = []
def parcourir(v, ou):
    if isinstance(v, dict):
        for k, x in v.items(): parcourir(x, f"{ou}.{k}")
    elif isinstance(v, list):
        for i, x in enumerate(v): parcourir(x, f"{ou}[{i}]")
    elif isinstance(v, str):
        for dom in re.findall(r"[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})", v):
            if not DOMAINES.search(dom.lower()): fautes.append(f"{ou} : courriel hors plage (domaine {dom})")
        for h in re.findall(r"[a-z][a-z0-9+.-]*://([^/:\s\"']+)", v):
            if not (DOMAINES.search(h.lower()) or h in ("localhost", "127.0.0.1") or h in SERVICES_PILE):
                fautes.append(f"{ou} : adresse hors plage ({h})")
        for g in re.findall(r"\b((?:com|org|net|be|fr|io)\.[a-z][a-z0-9_-]*)(?:[.:][A-Za-z0-9_.:-]*)?", v):
            if g not in ("com.example", "org.example", "net.example"): fautes.append(f"{ou} : coordonnée hors plage ({g}…)")
parcourir(sc, "scenario")
if fautes:
    for f in fautes: dire("ERREUR : " + f)
    dire("ERREUR : identifiant(s) hors de la plage fictive : rien n'a été envoyé"); sys.exit(1)
dire("OK : plage fictive respectée")

auth = "Basic " + base64.b64encode(f"{os.environ['HANGAR_DEMO_U']}:{os.environ['HANGAR_DEMO_M']}".encode()).decode()

def deb(paquet, version, arch):
    # Paquet Debian minimal construit à la volée (ar : debian-binary, control.tar.gz, data.tar.gz), données fictives.
    import io, tarfile, time
    def tgz(fichiers):
        b = io.BytesIO()
        with tarfile.open(fileobj=b, mode="w:gz") as t:
            for nom, contenu in fichiers:
                i = tarfile.TarInfo(nom); i.size = len(contenu); i.mtime = 0; t.addfile(i, io.BytesIO(contenu))
        return b.getvalue()
    control = (f"Package: {paquet}\nVersion: {version}\nArchitecture: {arch}\nMaintainer: Demo <demo@example.org>\n"
               "Description: Hangar demonstration package\n").encode()
    membres = [("debian-binary", b"2.0\n"), ("control.tar.gz", tgz([("./control", control)])), ("data.tar.gz", tgz([]))]
    out = b"!<arch>\n"
    for nom, c in membres:
        out += f"{nom + '/':<16}{0:<12}{0:<6}{0:<6}{'100644':<8}{len(c):<10}`\n".encode() + c + (b"\n" if len(c) % 2 else b"")
    return out

def multipart(champs):
    # « multipart » : champs texte ; un fichier est {"fichier": nom, "texte": contenu} ou {"fichier": nom, "deb": [P, V, A]}.
    limite = "hangar-demo-" + hashlib.sha256(json.dumps(champs, sort_keys=True).encode()).hexdigest()[:24]
    out = b""
    for nom, v in champs.items():
        out += f"--{limite}\r\n".encode()
        if isinstance(v, dict):
            contenu = deb(*v["deb"]) if "deb" in v else v.get("texte", "").encode()
            out += (f'Content-Disposition: form-data; name="{nom}"; filename="{v["fichier"]}"\r\n'
                    "Content-Type: application/octet-stream\r\n\r\n").encode() + contenu + b"\r\n"
        else:
            out += f'Content-Disposition: form-data; name="{nom}"\r\n\r\n{v}\r\n'.encode()
    out += f"--{limite}--\r\n".encode()
    return out, f"multipart/form-data; boundary={limite}"

# Variables du scénario remplacées à l'envoi (jamais écrites dans le scénario) : ${HANGAR_DEMO_LDAP_LECTURE_MDP}, mot de passe
# du compte de lecture de l'annuaire. Les autres ${…} (par exemple ${username} d'un modèle LDAP) restent tels quels.
# Connexion unique (SECURITE, F-SECURITE-056, 058, D-029) : secret du client OIDC « hangar » (.env), adresse de Keycloak
# vue du navigateur (localhost, port publié) et des serveurs (keycloak:8080, réseau de la pile), métadonnées SAML du
# royaume « hangar » lues à Keycloak (vides s'il ne répond pas : l'étape SAML échoue alors, nommée).
def descripteur_saml():
    try:
        u = f"http://127.0.0.1:{os.environ.get('HANGAR_KEYCLOAK_PORT', '8180')}/realms/hangar/protocol/saml/descriptor"
        with urllib.request.urlopen(urllib.request.Request(u), timeout=15) as r: return r.read().decode()
    except Exception as x:
        dire(f"Keycloak : métadonnées SAML illisibles ({type(x).__name__})"); return ""
VARIABLES = {"${HANGAR_DEMO_LDAP_LECTURE_MDP}": os.environ.get("HANGAR_DEMO_LDAP_LECTURE_MDP", ""),
             "${HANGAR_KEYCLOAK_CLIENT_SECRET}": os.environ.get("HANGAR_KEYCLOAK_CLIENT_SECRET", ""),
             "${HANGAR_KEYCLOAK_NAVIGATEUR}": f"http://localhost:{os.environ.get('HANGAR_KEYCLOAK_PORT', '8180')}",
             "${HANGAR_KEYCLOAK_PILE}": "http://keycloak:8080",
             # Setup initial (X-014) : compte administrateur = compte de la démonstration ; adresse publique : celle que
             # verront les navigateurs (HANGAR_DEMO_ADRESSE_PUBLIQUE de .env, par exemple celle du réseau local, D-021),
             # sinon l'adresse donnée à demo.sh.
             "${HANGAR_DEMO_UTILISATEUR}": os.environ.get("HANGAR_DEMO_U", ""),
             "${HANGAR_DEMO_MOT_DE_PASSE}": os.environ.get("HANGAR_DEMO_M", ""),
             "${HANGAR_DEMO_ADRESSE_PUBLIQUE}": os.environ.get("HANGAR_DEMO_ADRESSE_PUBLIQUE") or base}
def remplacer_tard(v):
    # Lues seulement si une étape en a besoin.
    if isinstance(v, str) and "${HANGAR_KEYCLOAK_SAML_METADONNEES}" in v:
        if "${HANGAR_KEYCLOAK_SAML_METADONNEES}" not in VARIABLES: VARIABLES["${HANGAR_KEYCLOAK_SAML_METADONNEES}"] = descripteur_saml()
    if isinstance(v, dict):
        for x in v.values(): remplacer_tard(x)
def remplacer(v):
    if isinstance(v, dict): return {k: remplacer(x) for k, x in v.items()}
    if isinstance(v, list): return [remplacer(x) for x in v]
    if isinstance(v, str):
        for nom, valeur in VARIABLES.items(): v = v.replace(nom, valeur)
    return v

def appel(e):
    # « corps » : JSON ; « corpsTexte » : corps brut (avec « entetes », par exemple un fichier envoyé à /repository/…) ;
    # « multipart » : formulaire multipart (envoi de composants, CONTENU).
    entetes = {"Authorization": auth, "Content-Type": "application/json", "Accept": "application/json"}
    corps = None
    if "corps" in e:
        remplacer_tard(e["corps"])
        corps = json.dumps(remplacer(e["corps"])).encode()
    elif "corpsTexte" in e:
        corps = e["corpsTexte"].encode()
        entetes["Content-Type"] = "application/octet-stream"
    elif "multipart" in e:
        corps, entetes["Content-Type"] = multipart(e["multipart"])
    entetes.update(e.get("entetes", {}))
    r = urllib.request.Request(base + e["chemin"], data=corps, method=e["methode"], headers=entetes)
    try:
        with urllib.request.urlopen(r, timeout=15) as rep: return rep.status
    except urllib.error.HTTPError as x: return x.code
    except Exception as x: return f"injoignable ({type(x).__name__})"

# Setup initial (X-014, D-032 ; contrat admin.yaml, /setup). Tant qu'il n'est pas fini, Hangar refuse tout le reste
# (503 setup.required). Une version sans assistant de setup (GET /api/v1/setup ≠ 200) n'a rien à passer.
def setup_requis():
    r = urllib.request.Request(base + "/api/v1/setup", headers={"Accept": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=15) as rep: return json.load(rep).get("required") is True
    except Exception: return False

def passer_setup():
    bloc = sc.get("setup")
    if not bloc: dire("ERREUR : le setup initial n'est pas fini et le scénario n'a pas de bloc « setup »"); sys.exit(1)
    jeton = os.environ.get("HANGAR_SETUP_TOKEN", "")
    if not jeton: dire("ERREUR : setup à passer, mais HANGAR_SETUP_TOKEN est absent de .env et des journaux des serveurs"); sys.exit(1)
    pot = http.cookiejar.CookieJar()
    ouvreur = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(pot))
    def s_appel(methode, chemin, corps=None):
        entetes = {"Accept": "application/json", "Content-Type": "application/json"}
        xsrf = next((c.value for c in pot if c.name == "XSRF-TOKEN"), None)
        if xsrf and methode != "GET": entetes["X-XSRF-TOKEN"] = xsrf
        donnees = None if corps is None else json.dumps(corps).encode()
        r = urllib.request.Request(base + chemin, data=donnees, method=methode, headers=entetes)
        try:
            with ouvreur.open(r, timeout=120) as rep:
                brut_rep = rep.read(); return rep.status, (json.loads(brut_rep) if brut_rep else None)
        except urllib.error.HTTPError as x:
            try: return x.code, json.loads(x.read() or b"null")
            except ValueError: return x.code, None
        except Exception as x: return f"injoignable ({type(x).__name__})", None
    def refus(rep):
        # Code et champs en défaut du problème rendu, jamais les valeurs envoyées (mots de passe, jeton).
        if not isinstance(rep, dict): return ""
        champs = ", ".join(f"{e.get('field')} {e.get('code')}" for e in rep.get("errors") or [])
        return f" [{rep.get('code')}{' : ' + champs if champs else ''}{' ; étape ' + rep['step'] if rep.get('step') else ''}]"
    statut, etat = s_appel("POST", "/api/v1/setup/session", {"token": jeton})
    if statut != 200: dire(f"ERREUR : setup : session refusée → {statut}{refus(etat)}"); sys.exit(1)
    offertes = [e["id"] for e in (etat.get("steps") or [])]
    dire(f"OK : setup : session ouverte (mode {etat.get('deploymentMode')}, {len(offertes)} étapes)")
    for e in bloc["etapes"]:
        if e["etape"] not in offertes:
            dire(f"OK : setup : {e['nom']} : étape non offerte par cette installation, sautée"); continue
        statut, rep = s_appel(e["methode"], e["chemin"], remplacer(e["corps"]) if "corps" in e else None)
        if statut in e["attendu"]: dire(f"OK : setup : {e['nom']} ({statut})")
        else: dire(f"ERREUR : setup : {e['nom']} : {e['methode']} {e['chemin']} → {statut}{refus(rep)}, attendu {e['attendu']}"); sys.exit(1)
    statut, rep = s_appel("POST", "/api/v1/setup/finish")
    if statut != 200: dire(f"ERREUR : setup : fin refusée → {statut}{refus(rep)}"); sys.exit(1)
    # Toutes les instances lèvent la garde du setup en 5 s au plus (RG-ADMIN-107).
    import time
    for _ in range(10):
        if not setup_requis(): break
        time.sleep(1)
    else: dire("ERREUR : setup : GET /api/v1/setup rend encore required après la fin"); sys.exit(1)
    dire("OK : setup initial fini par le scénario")

# 2. Périmée ?
requis = setup_requis()
empreinte = hashlib.sha256(brut).hexdigest()
ancien = json.load(open(tampon)) if os.path.isfile(tampon) else {}
raisons = []
if forcer: raisons.append("--forcer")
if ancien.get("empreinte") != empreinte: raisons.append("scénario nouveau ou modifié")
if ancien.get("base") != volume: raisons.append("base recréée")
if requis: raisons.append("setup initial pas fini")
c = sc.get("controle")
if c and not requis:
    s = appel(c)
    if s not in c["attendu"]: raisons.append(f"contrôle {c['methode']} {c['chemin']} → {s}")
if not raisons:
    dire("OK : démonstration à jour"); sys.exit(0)
if verif:
    dire("ERREUR : démonstration périmée : " + "; ".join(raisons)); sys.exit(1)
dire("recréation : " + "; ".join(raisons))
if requis: passer_setup()
for e in sc["etapes"]:
    s = appel(e)
    if s in e["attendu"]: dire(f"OK : {e['nom']} ({s})")
    elif s in e.get("deja", []): dire(f"OK : {e['nom']} (existe déjà, {s})")
    else: dire(f"ERREUR : {e['nom']} : {e['methode']} {e['chemin']} → {s}, attendu {e['attendu']}"); sys.exit(1)
json.dump({"empreinte": empreinte, "base": volume, "adresse": base}, open(tampon, "w"))
dire("OK : démonstration recréée par l'application")
PY
