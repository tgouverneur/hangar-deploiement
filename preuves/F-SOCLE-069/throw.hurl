# F-SOCLE-069 : Hangar n'offre pas de page de déclenchement d'erreur (RG-SOCLE-091, Q-TRV-002) : /throw.html répond 404,
# page d'erreur de Hangar, jamais une erreur 500 ni une trace ; ni par le répartiteur (écrans), ni sur le serveur même
# (port docker du répartiteur, adresse hors /v2, voir F-SOCLE-068).
GET {{base}}/throw.html?type=runtime&message=preuve
HTTP 404
[Asserts]
xpath "string(//title)" == "404 · Hangar"
body not contains "Exception"

GET http://127.0.0.1:{{docker_debut}}/throw.html?type=runtime&message=preuve
Accept: text/html
HTTP 404
[Asserts]
xpath "string(//title)" == "404 · Hangar"
body not contains "Exception"
body not contains "preuve"
