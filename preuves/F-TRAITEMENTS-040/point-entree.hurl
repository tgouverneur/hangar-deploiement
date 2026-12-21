# F-TRAITEMENTS-040 : point d'entrée de l'API (RG-TRAITEMENTS-066, RG-TRAITEMENTS-067 ; D-005). L'API de Hangar est servie
# sous /api/v1, en application/json, ses erreurs en application/problem+json ; les chemins de l'origine (/service/rest,
# ses versions v1, beta, internal, swagger.json) ne sont pas servis par l'API : le répartiteur rend la page des écrans
# (HTML), jamais une réponse de l'API ; un envoi y est refusé (405).
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.authenticated" exists

GET {{base}}/api/v1/tasks
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.status" == 401

GET {{base}}/service/rest/v1/tasks
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body not contains "\"items\""

GET {{base}}/service/rest/beta/security/users
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body not contains "\"userId\""

GET {{base}}/service/rest/internal/ui/user-telemetry
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"

GET {{base}}/service/rest/swagger.json
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body not contains "\"swagger\""

POST {{base}}/service/rest/v1/tasks/x/run
HTTP 405

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200

GET {{base}}/api/v1/tasks
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.items" exists

GET {{base}}/service/rest/v1/tasks
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body not contains "\"items\""
