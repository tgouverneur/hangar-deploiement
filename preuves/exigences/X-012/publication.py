"""X-016 (D-034) : essai local du pipeline de publication et fichier des versions (F-INSTALLATION-025, -027 ; spec
INSTALLATION § 7 : R-I-30, R-I-31 ; RG-INSTALLATION-031, -033, -034).

Une version d'essai neuve passe tout le pipeline (outils/publication-locale.sh) : images poussées au registre local avec
leur empreinte, PostgreSQL et nginx nommés à leur adresse de Docker Hub avec l'empreinte de leur index (D-043), chart empaqueté et poussé en OCI local,
qui tire ses images par étiquette et empreinte, relais nginx compris, et se surcharge (registre, empreinte vidée) (D-044), installeur et sa somme, entrée du fichier des versions conforme à
son schéma, site construit qui sert l'installeur, sa somme et le fichier des versions ; relancé pour la même version :
refusé, rien construit ; publication vers un registre extérieur sans HANGAR_PUBLIER : coupée. Arguments de
rejouer-preuves.sh : non utilisés.
"""
import hashlib, json, os, re, subprocess, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
from commun import DEPLOIEMENT, SORTIE, lancer, nouvelle_serie, publier

defauts = []
def controle(cond, m):
    print(("OK : " if cond else "ERREUR : ") + m, flush=True)
    if not cond: defauts.append(m)

n, _, _ = nouvelle_serie()
controle(publier(n) == 0, f"publication locale de {n} : code 0")
D = SORTIE / n
im = json.load(open(D / "images.json"))
for c in ("backend", "frontend"):
    controle(re.match(r"^sha256:[0-9a-f]{64}$", im[c]["digest"] or "") is not None, f"image {c} poussée avec son empreinte")
# D-043 : PostgreSQL et nginx sont les images officielles de Docker Hub, jamais recopiées dans le registre ; seule
# l'empreinte de leur index est relevée.
for c, ref in (("postgres", "docker.io/library/postgres:"), ("proxy", "docker.io/library/nginx:")):
    controle(im[c]["reference"].startswith(ref) and re.match(r"^sha256:[0-9a-f]{64}$", im[c]["digest"] or "") is not None,
             f"image {c} : {im[c]['reference']}@{im[c]['digest'][:19]}… (officielle, Docker Hub, figée par empreinte)")
tgz = list(D.glob("hangar-*.tgz"))
controle(len(tgz) == 1, f"chart empaqueté : {', '.join(t.name for t in tgz)}")
# D-044 : le chart publié tire hangar-backend et hangar-frontend par étiquette et empreinte (celles d'images.json), le relais
# docker sur l'image officielle de nginx figée par l'empreinte de « proxy » du fichier des versions (D-043).
if len(tgz) == 1:
    rendu = subprocess.run(["bash", "-c", '. outils/lib.sh; cd "$HANGAR_RACINE"; helm_ template essai "$1" --set database.host=db.example.org '
                            '--set database.existingSecret=db --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org '
                            '--set docker.enabled=true "${@:2}"', "_", str(tgz[0])], cwd=DEPLOIEMENT, capture_output=True, text=True)
    lignes = set(re.findall(r"(?m)^ +image: (\S+)$", rendu.stdout))
    attendues = {f"ghcr.io/tgouverneur/hangar/hangar-{c}:{n}@{im[c]['digest']}" for c in ("backend", "frontend")}
    attendues.add(f"{im['proxy']['reference']}@{im['proxy']['digest']}")
    controle(rendu.returncode == 0 and attendues <= lignes,
             f"chart publié : images figées par empreinte ({', '.join(sorted(lignes)) or rendu.stderr.strip()[-200:]})")
    entree_proxy = next((r["images"]["proxy"] for r in json.load(open(SORTIE / "versions.json"))["releases"] if r["version"] == n), {})
    controle(entree_proxy.get("digest") == im["proxy"]["digest"], "relais docker du chart : même empreinte que « proxy » du fichier des versions")
    sans = subprocess.run(["bash", "-c", '. outils/lib.sh; cd "$HANGAR_RACINE"; helm_ template essai "$1" --set database.host=db.example.org '
                           '--set database.existingSecret=db --set storage.s3.existingSecret=s3 --set ingress.host=hangar.example.org '
                           '--set image.registry=miroir.example.org/hangar --set image.backend.digest= --set image.frontend.digest=', "_",
                           str(tgz[0])], cwd=DEPLOIEMENT, capture_output=True, text=True)
    controle(f"image: miroir.example.org/hangar/hangar-backend:{n}\n" in sans.stdout and "@sha256:" not in sans.stdout,
             "chart publié surchargé (image.registry, empreintes vidées) : tiré par étiquette du miroir")
somme = (D / "install.sh.sha256").read_text().split()[0]
controle(hashlib.sha256((D / "install.sh").read_bytes()).hexdigest() == somme, "installeur et sa somme SHA-256 justes")
controle(f'HANGAR_INSTALLER_VERSION="{n}"' in (D / "install.sh").read_text(), "installeur marqué de sa version")
versions = json.load(open(SORTIE / "versions.json"))
entree = [r for r in versions["releases"] if r["version"] == n]
controle(len(entree) == 1, f"fichier des versions : une entrée {n}")
schema = json.load(open(DEPLOIEMENT / "publication" / "versions.schema.json"))
requis = set(schema["$defs"]["release"]["required"])
# « latest » : la plus grande version stable du fichier (RG-INSTALLATION-031), pas forcément celle de l'essai : le fichier de
# l'essai garde les versions des passes précédentes (1.0.x des essais de la VM, par exemple).
cle = lambda v: tuple(int(x) for x in v.split("."))
plus_grande = max((r["version"] for r in versions["releases"] if r.get("channel") == "stable"), key=cle)
controle(set(schema["required"]) <= set(versions) and versions["latest"] == plus_grande,
         f"fichier des versions : {', '.join(schema['required'])} ; latest {versions['latest']} (plus grande version stable : {plus_grande})")
controle(entree and requis <= set(entree[0]), f"entrée {n} : champs requis par le schéma présents ({', '.join(sorted(requis))})")
site = SORTIE / "site"
for f in ("install.sh", "install.sh.sha256", "releases/versions.json", f"releases/{n}/install.sh", "install-hangar.md", "llms.txt", "index.html"):
    controle((site / f).is_file(), f"site construit : /{f}")
controle(json.load(open(site / "releases/versions.json")) == versions, "site : /releases/versions.json = fichier des versions")
guide = (site / "install-hangar.md").read_text() if (site / "install-hangar.md").is_file() else ""
controle(f"This guide describes Hangar {n}." in guide and f"--version {n} " in guide,
         f"site : /install-hangar.md nomme la version publiée {n} (texte et helm install --version)")
r = subprocess.run(["bash", "outils/publication-locale.sh", n], cwd=DEPLOIEMENT, capture_output=True, text=True)
controle(r.returncode != 0 and "déjà" in (r.stdout + r.stderr), f"relancé pour {n} : refusé (code {r.returncode})")
r = subprocess.run(["bash", "outils/publication-chart.sh", n, "--registre", "oci://registry.example.org/hangar/charts",
                    "--sortie", str(D / "chart-coupe")], cwd=DEPLOIEMENT, capture_output=True, text=True,
                   env={k: v for k, v in os.environ.items() if k != "HANGAR_PUBLIER"})
controle("Publishing is disabled (D-034)." in (r.stdout + r.stderr), f"registre extérieur sans HANGAR_PUBLIER : publication coupée (code {r.returncode})")
sys.exit(1 if defauts else 0)
