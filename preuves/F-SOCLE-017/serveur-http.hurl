# F-SOCLE-017 : serveur HTTP : l'API répond sous /api/v1, en problème JSON pour une erreur.
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"

GET {{base}}/api/v1/inconnu
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"
