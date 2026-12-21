# F-SOCLE-027 : page d'erreur générique, sans liste de répertoires : la racine des dépôts, sans nom de dépôt, rend une
# erreur (vague 1 : 401 sans connexion ; depuis le rattrapage A, 400 : adresse sans dépôt, page de Hangar), jamais une liste.
GET {{base}}/repository/
HTTP 400
[Asserts]
header "Content-Type" contains "text/html"
body not contains "Index of"
