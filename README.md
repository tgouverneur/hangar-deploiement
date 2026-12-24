# hangar-deploiement

La pile Hangar en local (X-005) et les outils du projet. Prérequis sur le poste : **Docker** (avec `docker compose` v2),
**git**, **curl**, **python3**. Ni Java, ni Maven, ni Node : tout se construit dans Docker.

## Installer

```sh
git clone -b main https://github.com/tgouverneur/hangar-deploiement.git
cd hangar-deploiement
HANGAR_GIT_BASE=https://github.com/tgouverneur outils/installer.sh
```

`HANGAR_GIT_BASE` : d'où `installer.sh` et `espace-de-lot.sh` clonent les autres dépôts (`<base>/hangar-backend.git`…).

`installer.sh` crée `.env` depuis `.env.example`, clone `hangar-backend` et `hangar-frontend` à côté s'ils manquent (ou les
met à jour), contrôle l'isolement, refuse une base PostgreSQL d'une autre version, construit, lance et vérifie la santé.
Relancé, il met à jour. Hangar répond ensuite sur <http://localhost:8080/>.

## La pile (`docker-compose.yml`)

| Service | Rôle | Port sur 127.0.0.1 |
|---|---|---|
| `repartiteur` | nginx, sans affinité de session (X-002) : écrans, `/api/`, `/repository/`, dépôts docker ; HTTPS facultatif (`outils/https.sh activer`, RG-SOCLE-059 ; inactif par défaut ; pas de variante FIPS, Q-SOCLE-008) ; ses propres erreurs portent le seul libellé du statut (RG-SOCLE-131) | 8080 ; 18000-18099 (un port par dépôt docker) ; HTTPS `HANGAR_PORT_HTTPS` (HTTP + 363) |
| `backend-1`, `backend-2` | serveur Hangar, image construite depuis `../hangar-backend` (un `Dockerfile` à sa racine) | non exposés (8080 interne) |
| `frontend-1`, `frontend-2` | écrans Hangar, image construite depuis `../hangar-frontend` | non exposés (80 interne) |
| `postgres` | PostgreSQL 17 (X-004) | 5432 |
| `minio` | stockage S3 (X-007, D-003) | 9000, console 9001 |
| `openldap` | annuaire LDAP, domaine fictif `example.org` (D-003, D-004) | 1389 |
| `mailpit` | serveur de messagerie d'essai (D-003) | SMTP 1025, web 8025 |
| `keycloak` | SAML et OIDC (D-004, D-029) : royaume `hangar` importé (`keycloak/hangar-realm.json` : client OIDC `hangar`, client SAML `urn:hangar:saml`, utilisateurs fictifs `ssouser`, `ssoeve`) | 8180 |
| `recepteur-webhooks` | récepteur de webhooks local (D-027) : Hangar y envoie à `http://recepteur-webhooks:8080/<chemin>` ; il enregistre chaque appel, n'envoie rien ; journal `GET /_appels[?chemin=…]`, `DELETE /_appels` ; `/echec/<code>/…` répond ce code (variable Hurl `webhooks`, `HANGAR_WEBHOOKS` pour Playwright) | `HANGAR_PORT_WEBHOOKS` (HTTP + 10) |
| `serveur-tls` | serveur TLS d'essai (Q-COQUILLE-009, comme D-027) : certificats autosignés générés à chaque démarrage (`serveur-tls/entree.sh`, CN et nom alternatif `serveur-tls`, organisation `Hangar essai`, unité `HTTPS` sur 443 et `LDAPS` sur 636 : le port lu se reconnaît) ; répond en HTTPS (`https://serveur-tls`, 443) et en LDAPS (`ldaps://serveur-tls`, 636 : TLS terminé ici, relayé à `openldap:389`, qui reste en LDAP) ; sert à lire et approuver un certificat distant (F-COQUILLE-033, F-SECURITE-024, -029) ; réseau `interne` seul, aucune sortie (`[isolement]` le contrôle) | non exposé |
| `sortie` | mandataire filtrant : seule sortie des serveurs, vers les registres publics de D-003 (`sortie/autorises.txt`) et les hôtes qu'un administrateur a permis aux dépôts proxy (RG-SOCLE-132, API `/remote-hosts` ; fichier du volume `sortie-hotes`, écrit par les serveurs, relu à chaque demande, 5 s de cache) | non exposé |

Le stockage « fichier » est le volume `stockage-fichier`, partagé par les deux serveurs (X-007).

**Isolement** : serveurs et écrans ne sont branchés que sur le réseau `interne` (`internal: true`, sans route vers
l'extérieur). Pour lire un registre public (dépôts proxy, D-003), le serveur passe par `sortie` (`HTTP(S)_PROXY`,
`-Dhttps.proxyHost`), qui refuse toute autre destination et toute méthode d'écriture.

**Ce que le serveur reçoit** (variables d'environnement lues par `hangar-backend`, voir son README) : `HANGAR_DB_URL`,
`HANGAR_DB_USER`, `HANGAR_DB_PASSWORD`, `HANGAR_DATA_DIR` (volume `stockage-fichier`, partagé : `admin.password` et
stockage fichier), `HANGAR_STORAGE_TYPE`, `HANGAR_STORAGE_DIR`, `HANGAR_ADMIN_PASSWORD`, `HANGAR_S3_ENDPOINT`,
`HANGAR_S3_ACCESS_KEY`, `HANGAR_S3_SECRET_KEY`, `HANGAR_NOEUD`, et, pour les modules à venir, `HANGAR_LDAP_URL`,
`HANGAR_SMTP_HOST`, `HANGAR_SMTP_PORT`, `HANGAR_OIDC_ISSUER`, ainsi que `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY`,
`JAVA_TOOL_OPTIONS`. Santé sur `HANGAR_BACKEND_SANTE` (défaut `/actuator/health`) ; port du dépôt docker dans l'en-tête
`X-Hangar-Port-Docker`. Compte de la démonstration et des preuves : l'administrateur initial `admin`
(`HANGAR_ADMIN_PASSWORD`), tant que l'API n'a pas de gestion des utilisateurs.

Une pile d'essai d'un agent prend son propre `HANGAR_PROJET` et décale ses ports de `100 × n` (`pilotage/PHASE-3.md`).

## Les outils (`outils/`)

Chaque capacité de la méthode (`05-OUTILS.md`) est un script. Code de sortie vrai (0 : bon), relançable, attente bornée,
aucun secret affiché. Les essais positifs et négatifs sont datés dans `hangar-analysis/OUTILS.md`.

| Capacité | Commande |
|---|---|
| `[espace-de-lot]` | `outils/espace-de-lot.sh <lot> <dépôt>… [--branche b] [--lecture b]` |
| `[verifier-contrat]` | `outils/verifier-contrat.sh [--contrats d]` ; faux serveur : `outils/faux-serveur.sh lancer <module> [--port p]` |
| `[controler]` | `outils/controler.sh <backend\|frontend\|contrats\|deploiement\|site\|tout> [dossier]` (`site` : copies du site identiques au chart, à l'installeur et au design system, construction, tests Playwright) |
| `[installer]` | `outils/installer.sh [--sans-maj]` |
| `[sante]` | `outils/sante.sh [--attente s]` |
| `[demo]` | `outils/demo.sh [--forcer] [--verifier-seulement]` (scénario : `outils/demo/scenario.json` ; charge d'abord `outils/demo/ldap-demo.ldif` dans `openldap`, avec le compte de lecture `cn=readonly` et les mots de passe `HANGAR_LDAP_LECTURE_MOT_DE_PASSE` et `HANGAR_DEMO_LDAP_MOT_DE_PASSE` de `.env`) |
| `[rejouer-preuves]` | `outils/rejouer-preuves.sh [--fonction F-…] [--base url]` (preuves : `preuves/<F-…>/*.hurl`) |
| `[isolement]` | `outils/isolement.sh [--dynamique [--avec-registres]]` |
| `[confidentialite]` | `outils/confidentialite.sh [dépôt…]` (nexus-public requis : `<racine>/nexus-public` ou `HANGAR_NEXUS` ; commits exemptés : `outils/confidentialite-commits.txt`) |
| `[verrou]` | `outils/verrou.sh executer <ressource> -- <commande>` ; `prendre` / `rendre` / `etat` |
| `[publier]` | `outils/publier.sh <X.Y.Z> [--pousser]` |
| `[sauvegarder]` | `outils/sauvegarder.sh [--etat]` |

`tests/*.sh` : tests de ce dépôt, joués par `outils/controler.sh deploiement` (dont l'arrêt brutal sous charge, `tests/repartiteur.sh`). `origine/` : mise en route de nexus-public
(point de comparaison, D-007), tenue par un autre lot.

## Kubernetes : le chart Helm (`chart/hangar`, X-012)

Chart officiel (D-030) : serveurs et écrans à plusieurs répliques, Ingress (HTTPS en amont, D-031), mise à l'échelle,
PostgreSQL et S3 de l'exploitant (Secrets), jeton de setup dans les journaux des serveurs. Mode d'emploi (anglais) :
`chart/hangar/README.md` ; règles : `hangar-analysis/modules/installation/regles.md` (RG-INSTALLATION-001 à -011).

| Quoi | Commande |
|---|---|
| contrôle sans cluster (rendu, refus avec le message de la règle) | `tests/chart.sh` (joué par `outils/controler.sh deploiement`) |
| essai sur kind (installation, test, mise à jour sous lectures continues, échec et retour arrière, désinstallation) | `outils/verrou.sh executer pile-2 --attente 3600 -- outils/essai-chart-kind.sh` (outils dans `<racine>/.outils/`) |
| paquet du chart et envoi OCI (étape du pipeline de publication) | `outils/publication-chart.sh <X.Y.Z> [--registre oci://…]` : registre local permis, tout autre seulement avec `HANGAR_PUBLIER=oui` (posé par le workflow de publication seulement) |

## Installer Hangar sur une VM (`vm/`, X-012, X-014, X-017)

`vm/install.sh` est l'installeur livré aux exploitants (un seul fichier, textes en anglais) : sur une VM Debian 12 ou 13,
Ubuntu 22.04 ou 24.04, il installe Docker au besoin, pose Hangar (un serveur, un jeu d'écrans), PostgreSQL et un proxy HTTPS
(certificat auto-signé temporaire, puis celui de l'assistant de setup), en service systemd, et affiche l'adresse et le jeton de
setup. La même commande met à jour (sauvegarde, mise à jour, contrôle de santé, retour arrière automatique), revient en
arrière, sauvegarde, donne l'état et désinstalle. Règles : `hangar-analysis/modules/installation/regles.md`,
RG-INSTALLATION-013 à -032.

```sh
curl -fsSL <site>/install.sh | sudo bash -s -- --hostname hangar.example.org --versions-url <site>/releases/versions.json
sudo /opt/hangar/bin/install.sh status | update [--to X.Y.Z] | rollback | backup | uninstall [--purge]
```

Sur la VM : `/opt/hangar` (versions, liens `current` et `previous`, proxy), `/etc/hangar` (configuration, secrets, clés),
`/var/lib/hangar` (base, données du serveur : stockage, `tls/`, `update/`), `/var/backups/hangar`, `/var/log/hangar`.
La mise à jour demandée depuis l'écran Updates passe par `update/request.json`, pris par l'unité `hangar-update.path` ;
l'état revient dans `update/status.json` (contrat `admin.yaml`, `UpdateRequestFile`, `UpdateStatusFile`).

## Publier une version (`publication/`, X-016, D-040, D-041)

Les étapes sont des scripts appelés à l'identique par le workflow GitHub Actions (`.github/workflows/release.yml`, lancé par
une étiquette `vX.Y.Z` ; rien n'est envoyé tant que la variable de dépôt `HANGAR_PUBLIER` ne vaut pas `oui`) et par l'essai
local. Destinations : images `ghcr.io/tgouverneur/hangar/hangar-backend`, `…/hangar-frontend` et chart
`oci://ghcr.io/tgouverneur/charts/hangar`, signés par cosign sans clé, avec attestations de provenance
(`gh attestation verify`) ; `install.sh`, sa somme et les SBOM (SPDX) dans la GitHub Release `vX.Y.Z` ; site et fichier
des versions sur GitHub Pages, <https://hangar.espix.net/> (`/releases/versions.json`). PostgreSQL et nginx (pile de la VM) ne sont
pas publiés : le fichier des versions nomme les images officielles de Docker Hub, figées par l'empreinte de leur index
(D-043).

Vérifier une image publiée :

```sh
cosign verify ghcr.io/tgouverneur/hangar/hangar-backend:<X.Y.Z> \
  --certificate-identity-regexp '^https://github.com/tgouverneur/hangar-deploiement/.github/workflows/release.yml@' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
gh attestation verify oci://ghcr.io/tgouverneur/hangar/hangar-backend:<X.Y.Z> --owner tgouverneur
```


| Étape | Script | Produit |
|---|---|---|
| images | `publication/images.sh <v> --registre r --sortie d` | images serveur et écrans (amd64 et arm64 en CI) ; empreintes des images officielles de PostgreSQL et nginx relevées sur Docker Hub, rien de poussé (D-043) ; `images.json` (références et empreintes) |
| chart | `publication/chart.sh <v> --registre r --sortie d` | chart Helm en OCI (passe la main à `outils/publication-chart.sh` : lint, somme, garde D-034) ; empreinte OCI dans `hangar-<v>.oci-digest` |
| installeur | `publication/installeur.sh <v> --sortie d [--versions-url u] [--site-url u]` | `install.sh` marqué de sa version et des adresses du site, `install.sh.sha256` |
| fichier des versions | `publication/fichier-versions.sh ajouter … \| verifier f` | `versions.json` (`publication/versions.schema.json`) |
| site | `publication/site.sh <v> --sortie d --publication d --versions f` | site construit, avec `/install.sh` et `/releases/` |

Un registre hors de la boucle locale reçoit « Publishing is disabled (D-034). » et rien n'est envoyé.
Essai local : `outils/publication-locale.sh <X.Y.Z> [--adresse-site https://10.0.2.2:5443]` (registre `127.0.0.1:5000`,
sortie `<racine>/.publication`), `outils/publication-locale.sh servir | arreter`.

Essai sur VM (sous `[verrou]` `pile-1` ou `pile-2`) : `tests/vm/vm.sh demarrer` (Debian 13, image cloud officielle, qemu),
`tests/vm/versions-essai.sh N N+1 N+2` (versions d'essai de la mise à jour, N+2 jamais saine), `tests/vm/vm.sh arreter`.
Essai rapide sans VM : `tests/installeur-vm.sh` (joué par `outils/controler.sh deploiement`).

## Arrêter

```sh
docker compose down        # garde les données
docker compose down -v     # efface aussi les volumes (base, stockages)
```
