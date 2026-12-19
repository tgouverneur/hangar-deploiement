# Preuves rejouables

Une preuve par fonction livrée : `preuves/<F-…>/*.hurl` ([Hurl](https://hurl.dev), image `ghcr.io/orange-opensource/hurl:6.1.1`).
Rejouées par `outils/rejouer-preuves.sh` contre la pile (`--base` pour une autre adresse). Variables fournies :
`{{base}}`, `{{utilisateur}}`, `{{mot_de_passe}}` (secret, masqué). Chaque requête dit la réponse attendue (`HTTP <code>`) et
vérifie le résultat dans `[Asserts]` ; une preuve sans assertion est refusée. Une preuve est rejouable : elle crée ses propres
données (titres uniques, `{{newUuid}}`) et ne dépend pas de l'ordre.

Écrites par le vérificateur (12-verification). `F-ESSAI-001` est la fonction factice du socle ; elle est retirée avec elle.
