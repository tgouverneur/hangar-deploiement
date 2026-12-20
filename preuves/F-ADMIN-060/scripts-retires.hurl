# F-ADMIN-060, Q-ADMIN-005 (E-ADMIN-004) : avec les scripts du serveur, sont retirés le type de privilège « script »
# (absent de la liste, refusé à la création), l'API des scripts (404) et le contrôle de santé « Scripting » (absent des
# contrôles des deux instances, y compris dans leur dernière publication).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/privilege-types
HTTP 200
[Asserts]
jsonpath "$.items[*].id" not includes "script"
jsonpath "$.items[*].id" includes "wildcard"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{ "name": "preuve-script-060", "description": "retiré", "type": "script", "properties": { "name": "x", "actions": "run" } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.privilege.type.unknown"

GET {{base}}/api/v1/scripts
HTTP 404
[Asserts]
header "Content-Type" contains "json"

GET {{base}}/api/v1/health
HTTP 200
[Captures]
i1: jsonpath "$.items[0].instance.id"
i2: jsonpath "$.items[1].instance.id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/health/{{i1}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" not includes "Scripting"
jsonpath "$.checks[*].name" includes "Processors"

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" not includes "Scripting"
jsonpath "$.checks[*].name" includes "Processors"

GET {{base}}/api/v1/health/{{i1}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" not includes "Scripting"

GET {{base}}/api/v1/health/{{i2}}
HTTP 200
[Asserts]
jsonpath "$.checks[*].name" not includes "Scripting"
