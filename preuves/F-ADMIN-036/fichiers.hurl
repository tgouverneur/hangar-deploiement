# F-ADMIN-036 : liste des fichiers journaux, par instance : les deux instances de la grappe, chacune avec hangar.log.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2
jsonpath "$.items[*].state" not includes "stopped"

GET {{base}}/api/v1/logs/instances/{{i1}}/files
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "hangar.log"
jsonpath "$.items[*].name" includes "request.log"

GET {{base}}/api/v1/logs/instances/{{i2}}/files
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "hangar.log"

GET {{base}}/api/v1/logs/instances/inconnue/files
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"
