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
