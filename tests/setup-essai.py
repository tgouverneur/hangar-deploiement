#!/usr/bin/env python3
"""Assistant de setup mené par l'API sur une installation neuve (X-014, D-032 ; spec INSTALLATION § 7 : R-I-01, R-I-08,
R-I-22 ; contrat admin.yaml, /setup ; commun.yaml, /session).

    HANGAR_SETUP_TOKEN=… HANGAR_ESSAI_UTILISATEUR=… HANGAR_ESSAI_MOT_DE_PASSE=… \\
      python3 -I tests/setup-essai.py <adresse publique https://hôte[:port]> --vers <ip:port> --mode vm|kubernetes \\
        [--certificat f --cle f] [--fichier-essai]

Joué par tests/vm/essai-vm.sh (VM) et outils/essai-chart-kind.sh (kind), contre une installation dont le setup n'est pas
fait. Les requêtes partent vers <ip:port> avec le nom de l'adresse publique (Host et SNI), sans vérifier le certificat
(auto-signé temporaire ou d'essai : il est contrôlé à part, par openssl, dans les scripts appelants).
Contrôles, dans l'ordre (chacun « OK : … » ou « ERREUR : … » ; code 1 au premier défaut) :
  1. avant le jeton : GET /api/v1/setup → required, sans session ; toute autre API → 503 setup.required ; aucune connexion
     possible, même avec un nom de compte courant (aucun compte par défaut) ;
  2. jeton faux → 401 setup.token.invalid ; jeton juste → session, mode de déploiement attendu, étapes du mode (certificat
     HTTPS seulement sur VM) ;
  3. chaque étape enregistrée (200) et marquée valid ; sur VM, certificat téléversé si --certificat ;
  4. fin → 200 ; l'assistant ne revient plus (required: false, jeton → 409 setup.finished) ;
  5. aucun compte par défaut : seul le compte nommé se connecte ; « admin » refusé ; la liste des utilisateurs ne porte que
     lui (et le compte anonyme, désactivé) ; accès invité refusé.
  6. --fichier-essai : un fichier envoyé dans maven-releases (dépôt par défaut créé par le setup), relu.
Aucun secret n'est affiché : ni le jeton, ni les mots de passe, ni la clé.
"""
import argparse, http.client, json, os, secrets, ssl, sys, time, base64

p = argparse.ArgumentParser()
p.add_argument("adresse")
p.add_argument("--vers", required=True)
p.add_argument("--mode", required=True, choices=["vm", "kubernetes"])
p.add_argument("--certificat")
p.add_argument("--cle")
p.add_argument("--fichier-essai", action="store_true")
a = p.parse_args()

hote_port = a.adresse.split("://", 1)[1].rstrip("/")
hote = hote_port.split(":")[0]
ip, port = a.vers.rsplit(":", 1)
JETON = os.environ.get("HANGAR_SETUP_TOKEN", "")
UTIL = os.environ.get("HANGAR_ESSAI_UTILISATEUR", "")
MDP = os.environ.get("HANGAR_ESSAI_MOT_DE_PASSE", "")
if not (JETON and UTIL and MDP):
    print("ERREUR : HANGAR_SETUP_TOKEN, HANGAR_ESSAI_UTILISATEUR et HANGAR_ESSAI_MOT_DE_PASSE sont requis"); sys.exit(2)

ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
cookies = {}


class Connexion(http.client.HTTPSConnection):
    def connect(self):
        import socket
        s = socket.create_connection((ip, int(port)), timeout=self.timeout)
        self.sock = ctx.wrap_socket(s, server_hostname=hote)


def appel(methode, chemin, corps=None, entetes=None, brut=None):
    e = {"Host": hote_port, "Accept": "application/json"}
    if corps is not None: e["Content-Type"] = "application/json"
    if cookies: e["Cookie"] = "; ".join(f"{k}={v}" for k, v in cookies.items())
    if methode != "GET" and "XSRF-TOKEN" in cookies: e["X-XSRF-TOKEN"] = cookies["XSRF-TOKEN"]
    e.update(entetes or {})
    donnees = brut if brut is not None else (None if corps is None else json.dumps(corps).encode())
    for essai in range(3):
        try:
            c = Connexion(hote, int(port), timeout=120)
            c.request(methode, chemin, body=donnees, headers=e)
            r = c.getresponse(); b = r.read()
            break
        except (ConnectionError, TimeoutError, OSError):
            if essai == 2: raise
            time.sleep(3)
    for v in r.headers.get_all("Set-Cookie") or []:
        nom, _, reste = v.partition("=")
        cookies[nom.strip()] = reste.split(";", 1)[0]
    try: j = json.loads(b) if b else None
    except ValueError: j = None
    return r.status, j, b


def ok(m): print(f"OK : {m}", flush=True)
def ko(m): print(f"ERREUR : {m}", flush=True); sys.exit(1)
def verifier(cond, m):
    ok(m) if cond else ko(m)
def code(j): return (j or {}).get("code") if isinstance(j, dict) else None


# 1. Avant le jeton.
s, j, _ = appel("GET", "/api/v1/setup")
verifier(s == 200 and j.get("required") is True and j.get("session") is False and j.get("steps") is None,
         f"GET /api/v1/setup sans session : {s}, required={j and j.get('required')}, étapes cachées")
s, j, _ = appel("GET", "/api/v1/repositories")
verifier(s == 503 and code(j) == "setup.required", f"GET /api/v1/repositories avant le setup : {s} {code(j)}")
s, j, _ = appel("GET", "/api/v1/security/users")
verifier(s == 503 and code(j) == "setup.required", f"GET /api/v1/security/users avant le setup : {s} {code(j)}")
for nom in ("admin", "administrator", UTIL):
    s, j, _ = appel("POST", "/api/v1/session", {"username": nom, "password": secrets.token_urlsafe(12)})
    verifier(s != 200, f"connexion « {nom if nom != UTIL else 'compte prévu'} » avant le setup refusée : {s} {code(j)}")

# 2. Jeton.
s, j, _ = appel("POST", "/api/v1/setup/session", {"token": secrets.token_urlsafe(36)})
verifier(s == 401 and code(j) == "setup.token.invalid", f"jeton faux : {s} {code(j)}")
s, etat, _ = appel("POST", "/api/v1/setup/session", {"token": JETON})
verifier(s == 200 and etat.get("session") is True, f"jeton juste : {s}, session ouverte")
verifier(etat.get("deploymentMode") == a.mode, f"mode de déploiement : {etat.get('deploymentMode')} (attendu {a.mode})")
ids = [e["id"] for e in etat["steps"]]
verifier(("https-certificate" in ids) == (a.mode == "vm"),
         f"{len(ids)} étapes ({', '.join(ids)}) ; certificat HTTPS {'offert' if 'https-certificate' in ids else 'absent'}")
brouillon = etat.get("draft") or {}

# 3. Étapes.
def lire(nom):
    return open(nom).read() if nom else None

corps = {
    "public-address": ("PUT", {"publicAddress": a.adresse.rstrip("/")}),
    "https-certificate": ("PUT", {"mode": "upload", "certificate": lire(a.certificat), "privateKey": lire(a.cle)}
                          if a.certificat else {"mode": "self-signed", "certificate": None, "privateKey": None}),
    "formats": ("PUT", {"formats": {f: True for f in ("maven2", "apt", "raw", "docker", "npm", "pypi", "helm")}}),
    "default-repositories": ("PUT", {"create": True}),
    "sign-in-sources": ("PUT", {"ldap": None, "saml": None, "oidc": None}),
    "passwords-and-sessions": ("PUT", {"minimumLength": 12, "requireUpperCase": False, "requireLowerCase": False,
                                       "requireDigit": False, "requireOther": False, "sessionTimeoutMinutes": 30}),
    "administrator-account": ("PUT", {"userId": UTIL, "firstName": "Test", "lastName": "Operator",
                                      "email": "operator@example.org", "password": MDP}),
    "guest-access": ("PUT", {"enabled": False}),
    "email": ("PUT", {"sendEmail": False, "smtp": None}),
    "updates": ("PUT", {"enabled": False, "url": None}),
}
for e in ids:
    if e == "review": continue
    if e == "encryption-key":
        s, j, _ = appel("GET", "/api/v1/setup/steps/encryption-key")
        verifier(s == 200 and j.get("keyId"), f"étape encryption-key : clé lue ({s}, source {j and j.get('source')}, valeur non affichée)")
        m, c = "PUT", {"confirmed": True}
    elif e == "storage":
        m, c = "PUT", brouillon.get("storage") or {"kind": "file", "s3": None}
    elif e in corps:
        m, c = corps[e]
    else:
        ko(f"étape inconnue de l'essai : {e}")
    s, j, _ = appel(m, f"/api/v1/setup/steps/{e}", c)
    champs = ", ".join(f"{x.get('field')} {x.get('code')}" for x in (j or {}).get("errors") or []) if isinstance(j, dict) else ""
    verifier(s == 200, f"étape {e}{' (' + c.get('kind', '') + ')' if e == 'storage' else ''}"
                       f"{' (téléversé)' if e == 'https-certificate' and a.certificat else ''} : {s} {code(j) or ''} {champs}".rstrip())
s, etat, _ = appel("GET", "/api/v1/setup")
pas_valides = [e["id"] for e in etat["steps"] if e["id"] != "review" and e["state"] != "valid"]
verifier(s == 200 and not pas_valides and etat.get("currentStep") == "review",
         f"toutes les étapes valides, étape courante {etat.get('currentStep')} {pas_valides or ''}".rstrip())

# 4. Fin.
s, j, _ = appel("POST", "/api/v1/setup/finish")
verifier(s == 200, f"fin du setup : {s} {code(j) or ''}".rstrip())
cookies.clear()
for _ in range(15):
    s, j, _ = appel("GET", "/api/v1/setup")
    if s == 200 and j.get("required") is False: break
    time.sleep(1)
verifier(s == 200 and j.get("required") is False, "l'assistant ne revient plus (required: false)")
s, j, _ = appel("POST", "/api/v1/setup/session", {"token": JETON})
verifier(s == 409 and code(j) == "setup.finished", f"jeton après la fin : {s} {code(j)}")

# 5. Aucun compte par défaut.
for nom in ("admin", "administrator", "root"):
    s, j, _ = appel("POST", "/api/v1/session", {"username": nom, "password": secrets.token_urlsafe(12)})
    verifier(s == 401, f"connexion « {nom} » : {s} {code(j)}")
s, j, _ = appel("GET", "/api/v1/repositories")
verifier(s in (401, 403), f"accès invité refusé : GET /api/v1/repositories sans session → {s}")
s, j, _ = appel("POST", "/api/v1/session", {"username": UTIL, "password": MDP})
verifier(s == 200 and j.get("administrator") is True, f"connexion du compte nommé : {s}, administrateur")
s, j, _ = appel("GET", "/api/v1/security/users")
liste = j if isinstance(j, list) else (j or {}).get("items") or (j or {}).get("users") or []
noms = sorted(u.get("userId") or u.get("id") for u in liste)
autres = [n for n in noms if n not in (UTIL, "anonymous")]
verifier(s == 200 and UTIL in noms and not autres, f"utilisateurs : {len(noms)} ({', '.join(n if n != UTIL else 'compte nommé' for n in noms)})")
s, j, _ = appel("GET", "/api/v1/repositories")
depots = sorted(r.get("name") for r in (j if isinstance(j, list) else (j or {}).get("items") or []))
verifier(s == 200 and "maven-releases" in depots, f"dépôts par défaut créés : {', '.join(depots)}")

# 6. Fichier d'essai.
if a.fichier_essai:
    auth = {"Authorization": "Basic " + base64.b64encode(f"{UTIL}:{MDP}".encode()).decode()}
    chemin = "/repository/maven-releases/org/example/essai/1.0/essai-1.0.txt"
    contenu = b"Hangar install test file\n"
    s, _, _ = appel("PUT", chemin, entetes={**auth, "Content-Type": "text/plain"}, brut=contenu)
    verifier(s in (200, 201), f"fichier d'essai envoyé dans maven-releases : {s}")
    s, _, b = appel("GET", chemin, entetes=auth)
    verifier(s == 200 and b == contenu, f"fichier d'essai relu : {s}")
ok("setup initial mené de bout en bout : installation prête, aucun compte par défaut")
