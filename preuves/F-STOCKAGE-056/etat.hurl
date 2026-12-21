# F-STOCKAGE-056 : état transmis à l'écran sur la base (RG-STOCKAGE-105) : dans Hangar, seul l'indicateur « base
# PostgreSQL » reste, toujours vrai, lu par l'écran Database ; les indicateurs « base activée » et « mode développeur »
# n'ont plus d'objet et n'apparaissent pas dans l'état de l'interface.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/database
HTTP 200
[Asserts]
jsonpath "$.postgresql" == true

GET {{base}}/api/v1/database
HTTP 200
[Asserts]
jsonpath "$.postgresql" == true

GET {{base}}/api/v1/ui/state
HTTP 200
[Asserts]
body not contains "datastore"
body not contains "developer"
