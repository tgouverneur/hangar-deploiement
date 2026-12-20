# F-STOCKAGE-059 : le stockage « default » (File) est créé au premier démarrage, en marche.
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
