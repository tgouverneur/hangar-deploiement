# F-SOCLE-027 : sur le serveur lui-même (port docker du répartiteur, adresse hors /v2 : voir F-SOCLE-068), aucune liste
# du contenu d'un dossier (RG-SOCLE-054) : un dossier de ressources répond par la page d'erreur de Hangar ; une requête
# refusée par le serveur HTTP avant l'application (adresse mal encodée, RG-SOCLE-131) reçoit les en-têtes sans cache et
# le seul libellé du statut, sans nom ni version du serveur.
GET http://127.0.0.1:{{docker_debut}}/static/
Accept: text/html
HTTP 404
[Asserts]
header "Content-Type" contains "text/html"
xpath "string(//title)" == "404 · Hangar"
body not contains "Index of"
body not contains "Directory"

GET http://127.0.0.1:{{docker_debut}}/assets/
Accept: text/html
HTTP 404
[Asserts]
body not contains "Index of"
