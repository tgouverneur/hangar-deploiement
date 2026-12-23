# Preuves rejouables

Une preuve par fonction livrée, dans `preuves/<F-…>/`, rejouée par `outils/rejouer-preuves.sh` contre la pile (`--base`
pour une autre adresse). Aucun résultat enregistré n'est cru : tout est rejoué.

- **API** : `*.hurl` ([Hurl](https://hurl.dev), image `ghcr.io/orange-opensource/hurl:6.1.1`). Variables fournies :
  `{{base}}`, `{{utilisateur}}`, `{{mot_de_passe}}` (secret, masqué), `{{mailpit}}` (API de Mailpit de la pile, pour lire un
  courriel envoyé), `{{s3_cle}}` et `{{s3_secret}}` (MinIO de la pile, secrets). Chaque requête dit la réponse attendue
  (`HTTP <code>`) et vérifie le résultat dans `[Asserts]` ; une preuve sans assertion est refusée.
- **Écran** : `*.spec.ts` ([Playwright](https://playwright.dev) 1.66.1, image `mcr.microsoft.com/playwright:v1.66.1-noble`),
  jouée dans un navigateur contre la vraie pile (écrans et serveurs). Outillage commun : `package.json` et
  `package-lock.json` (installés une fois par `npm ci` dans `node_modules/`, ignoré par git), `playwright.config.ts`,
  `aide-ecrans.ts` (connexion, API d'administration, accès invité). Une erreur de la console fait échouer la preuve ;
  une preuve sans `expect(` est refusée.

Une preuve est rejouable : elle crée ses propres données (identifiants uniques), les supprime, et ne dépend pas de
l'ordre. Elle s'appuie sur les comptes de la démonstration (`outils/demo/scenario.json` : alice, bob, carol désactivée,
accès invité actif) : lancer `[demo]` avant sur une pile neuve. Les preuves qui coupent l'accès invité le rétablissent.

Écrites par le vérificateur (12-verification). Socle : session (`F-COQUILLE-004`, `-005`, `-013`). Vague 1 : SOCLE,
SECURITE, COQUILLE. Vague 2 : TRAITEMENTS, ADMIN, STOCKAGE (une fonction proche d'une autre reprend parfois son parcours,
en le disant en première ligne). Vague 3 : DEPOTS, FORMATS, CONTENU ; aides `aide-depots.ts` (dépôt d'essai, envoi raw et maven par
l'API, lecture du journal d'audit des deux instances) ; les preuves des formats jouent le client (Basic sur /repository/, comme
mvn, curl, twine, ChartMuseum) ; deux preuves lisent Maven Central par un proxy (F-FORMATS-031, -052 ; registre public permis
par D-003). Une preuve qui échoue en chemin peut laisser sa donnée (tâche, stockage, gel) : la
supprimer avant de rejouer (deux tâches aux mêmes réglages sont refusées). Exigences : `exigences/X-002/rejouer.sh` (dont `vague3.py`).

Rattrapage A, CONTENU (vérification) : essais obligatoires en deux temps de Q-CONTENU-008 (`F-CONTENU-0xx/sans-droit.hurl` :
droits ailleurs seulement → 404 ou 403 selon le contrat, aucun droit → 403) ; sélecteur de contenu (`F-CONTENU-005/selecteur.hurl`,
Q-CONTENU-005 à -007) ; étiquettes par l'API et à l'écran ; recherche docker, npm, PyPI, Helm après un dépôt par le protocole du
format (aide `aide-formats.ts` : archives .tar.gz, npm publish, twine, ChartMuseum, docker push sur le port publié, variable
`HANGAR_PORT_DOCKER_DEBUT` / `{{docker_debut}}`). Exigences : `exigences/D-023/clients.sh` (vrais clients docker et npm, plus
twine, ChartMuseum et mvn par curl : contenu vu par l'arbre, la recherche, l'API et l'aperçu de nettoyage), `exigences/X-002/contenu-ra.py`.

Rejeu limité à l'impact (D-024) : `outils/rejouer-preuves.sh --module CONTENU --echantillon` rejoue les fonctions livrées de
CONTENU et une fonction livrée de chaque autre module ; sans `--module`, toutes (rejeu complet, dû une fois avant la recette).

Rattrapage E, COQUILLE (vérification) : preuves des pièces communes jouées sur de vrais écrans (aides `aide-coquille.ts` :
réglages de l'interface changés dans le seul navigateur par l'état reçu, pour l'inactivité d'une minute ou le débogage ;
`aide-coquille-menu.ts`) ; accès invité coupé (About et adresse inconnue → « Sign in », Q-COQUILLE-007, -008) ; usage du client
docker compté (F-COQUILLE-052/docker.spec.ts, seule) ; sans droit → 401 / 403 (`sans-droit.hurl`). Exigences :
`exigences/X-002/coquille-re.py` (en-tête Server et accès invité vus par l'autre instance en 5 s, titre des réglages).

Rattrapage E, FORMATS (vérification) : cas R76 (`F-FORMATS-068/anonyme.hurl`, copié en 069 et 070 : accès anonyme actif, toute
requête /v2/… sans identifiants en 401, lecteur docker 200 puis 403 à l'envoi, sans droit sur docker 403) ; index Maven
(`F-FORMATS-030/index.hurl`, copié en 035, 058, 059 : tâches de publication et de retrait, hosted, proxy vers le hosted de la pile
par le répartiteur, groupe) ; proxy Docker Hub (`F-FORMATS-072`, hôte de diffusion `production.cloudfront.docker.com`) ; proxy npm
à portée (`F-FORMATS-078`) ; agent utilisateur d'un proxy maven lu par le récepteur D-027 (`F-FORMATS-032`) ; les sept formats
servis par les deux instances (`F-FORMATS-010`).

Étape 7, outillage (2026-12-22) :
- **Scénario d'une fonction qu'aucune opération ne déclenche** (Q-TRAITEMENTS-007, comme D-028) : `preuves/<F-…>/scenario`
  nomme `<dossier>/<nom>.py` de `exigences/` ; `rejouer-preuves.sh` le joue en dernier, seul, depuis l'hôte
  (`python3 <scénario> <base> <mot de passe admin> <projet>`), puis attend les deux instances. `F-TRAITEMENTS-021/scenario` →
  `exigences/Q-TRAITEMENTS-007/file-mise-a-niveau.py` : stockage d'essai aux mesures faussées, gel, entrée
  `blobstore.metrics.reconcile` déposée en base dans la file (datée de 2 jours), contrôle « Pending upgrade tasks » malsain sur
  les deux instances, dégel, tâche lancée une fois (journal de tâche lu par l'API des journaux), mesures recomptées lues par
  l'API du stockage, entrée retirée de la file, contrôle sain. Jusqu'à deux fois le cache du contrôle (5 min) : ~12 min.
- **Serveur TLS d'essai** (Q-COQUILLE-009) : service `serveur-tls` de la pile, joignable par les serveurs seuls :
  `https://serveur-tls` (443) et `ldaps://serveur-tls` (636, sans port : RG-COQUILLE-086), certificats autosignés générés à
  chaque démarrage (CN et nom alternatif `serveur-tls`, organisation « Hangar essai », unité « HTTPS » sur 443 et « LDAPS »
  sur 636 : `ldaps://serveur-tls` sans port rend l'unité LDAPS) ; les preuves des certificats distants
  (F-COQUILLE-033, F-SECURITE-024, -029) le lisent par l'API, l'approuvent puis le retirent du magasin de confiance.

X-014, FORMATS (vérification, 2026-12-23) : `F-FORMATS-088/formats.hurl` et `ecran.spec.ts` jouent l'API et l'écran
Administration > Repository > Formats sur la pile de démonstration sans rien changer (refus seulement : 404, 400, 403,
409 `format.in-use`). La bascule réelle passe par une installation neuve montée à côté de la pile :
`exigences/F-FORMATS-090/setup-formats.py` (passes `api`, `sans-maven`, `ecran` ; base `hangar_x014f`, conteneurs
`<pile>-x014f-*`, noms distincts de ceux de `exigences/X-014/` pour que les deux coexistent), appelé par
`F-FORMATS-089/scenario` (`formats-coupes.py` : passe `api`) et `F-FORMATS-090/scenario` (`etape-formats.py` : passes
`sans-maven` et `ecran`, `assistant-formats.ecran.ts`). Chaque passe : ~2 à 4 min (démarrage d'un serveur neuf).
