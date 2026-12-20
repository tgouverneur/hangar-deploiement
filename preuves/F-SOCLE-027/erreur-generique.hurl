# F-SOCLE-027 : page d'erreur générique, sans liste de répertoires : une ressource absente du serveur rend une erreur.
GET {{base}}/repository/
HTTP 401
[Asserts]
header "Content-Type" contains "problem+json"
body not contains "Index of"
