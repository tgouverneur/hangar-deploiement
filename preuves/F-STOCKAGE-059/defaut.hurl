# F-STOCKAGE-059 (X-014, RG-STOCKAGE-124) : le stockage « default » existe, en marche, créé par la fin du setup et non plus au
# premier démarrage ; la démonstration choisit « Shared folder » à l'étape « Storage » (outils/demo/scenario.json), d'où File.
GET {{base}}/api/v1/storages
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/storages
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name=='default')].kind" includes "file"
jsonpath "$.items[?(@.name=='default')].status" includes "running"
jsonpath "$.items[0].fileCount" >= 0

GET {{base}}/api/v1/storages?q=defau
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "default"
jsonpath "$.items[*].kind" not includes "group"
