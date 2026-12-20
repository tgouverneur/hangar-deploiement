# F-DEPOTS-121 : API interne des écrans : liste filtrée (q), détail d'un dépôt, recettes.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/repositories?q=demo-ra
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "demo-raw"
jsonpath "$.items[*].name" not contains "maven-public"

GET {{base}}/api/v1/repositories/demo-raw
HTTP 200
[Asserts]
jsonpath "$.name" == "demo-raw"

GET {{base}}/api/v1/repository-recipes
HTTP 200
[Asserts]
jsonpath "$.items" count == 20
