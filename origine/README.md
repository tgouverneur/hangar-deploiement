# nexus-public, point de comparaison

Sonatype Nexus Repository OSS **Core 3.89.0-09** (l'application d'origine, alias `nexus`, commit `81002aaed3`), construit et lancé
dans Docker sur des données fictives, pour comparer Hangar à son origine (D-007). Édition CORE : assemblage
`public/selfhosted/assemblies/nexus-repository-core`.

## Commandes

Depuis ce dossier :

| But | Commande |
|---|---|
| Lancer (construit l'image si elle manque) | `./origine.sh lancer` |
| Arrêter (garde les données) | `./origine.sh arreter` |
| Tout supprimer (conteneurs, volume, image) | `./origine.sh purger` |
| Construire seulement | `./origine.sh construire` |
| Données fictives d'essai | `./origine.sh donnees` |
| État | `./origine.sh etat` |
| Mot de passe admin | `./origine.sh mot-de-passe` |

L'application répond sur <http://localhost:8081> (`ORIGINE_PORT` pour un autre port), utilisateur `admin`. La première
construction prend de 15 à 40 minutes ; le démarrage, de 1 à 3 minutes.

## Ce qui est fait, et pourquoi

- **Source en lecture seule.** `nexus-public` (cherché dans les dossiers parents, ou `NEXUS_PUBLIC`) est passé à la construction
  comme contexte nommé, puis cloné dans l'image au commit figé (`NEXUS_COMMIT`). Rien n'est écrit dans le dossier source.
- **Accès réseau de la construction (D-007)** : Maven Central (`maven-settings.xml` redirige vers lui tout dépôt Maven) et le
  registre npm (corepack et Yarn 4). Node 22, Java 21 et Maven 3.9 viennent des images de base ; le téléchargement de Node et de
  Yarn par `frontend-maven-plugin` (nodejs.org, github.com) est désactivé et les écrans sont construits directement avec Yarn
  (`build-no-lint`, ce que fait le profil `public`).
- **Aucun accès réseau à l'exécution.** Le conteneur `nexus` est sur un réseau Docker interne, sans sortie ; un relais nginx
  (flux TCP passé tel quel) publie seulement `127.0.0.1:8081`. D-007 permettrait les registres publics de D-003 aux dépôts proxy,
  mais Docker ne filtre pas par adresse : les dépôts proxy (`maven-central`…) de l'origine échouent donc ici.
- **Aucun secret par défaut.** Le mot de passe administrateur est tiré au hasard au premier démarrage
  (`nexus.security.randompassword`, vrai par défaut) et lu dans `/nexus-data/admin.password` ; il disparaît quand on le change
  à l'écran d'accueil : passez alors le nouveau dans `ORIGINE_MDP` pour `donnees`.
- **Données fictives seulement** (`PROJET.md` § 4) : `./origine.sh donnees` crée `raw-essai` (fichier `example.org/bonjour.txt`)
  et `maven-essai` (composant `com.example:demo:1.0.0`). Les données vivent dans le volume `hangar-origine_donnees`.
- **Tests de nexus-public non lancés** : c'est un point de comparaison, pas une recette de l'origine.
- Projet compose `hangar-origine` ; mémoire Java bornée à 2 Go (`JAVA_MAX_MEM`).

## Constaté au premier lancement (2026-12-19)

- Construction : environ 11 minutes (Yarn 95 s, écrans 58 s, Maven 464 s) ; image `hangar-origine/nexus-core:3.89.0-09`, 482 Mo.
- Démarrage : moins d'une minute ; en-tête `Server: Nexus/3.89.0-09 (CORE)` ; état Docker `healthy`.
- Dépôts créés d'office par l'origine : `maven-releases`, `maven-snapshots`, `maven-central` (proxy, sans sortie ici), `maven-public`.
- Accès anonyme refusé (401) tant que l'écran d'accueil (onboarding) ne l'a pas réglé : comportement d'origine, gardé.
