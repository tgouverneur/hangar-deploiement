# F-DEPOTS-104 : API, liste des dépôts (nom, format, genre, adresse) : pour l'administrateur et pour un visiteur (accès
# invité de la démonstration) ; l'adresse est celle de la pile.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

GET {{base}}/api/v1/browsable-repositories
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "demo-raw"
jsonpath "$.items[?(@.name == 'demo-raw')].url" contains "{{base}}/repository/demo-raw/"

GET {{base}}/api/v1/browsable-repositories
[Cookies]
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "demo-raw"
