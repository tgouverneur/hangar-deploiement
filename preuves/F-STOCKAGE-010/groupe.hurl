# F-STOCKAGE-010 : stockage Group : membres dans l'ordre et règle de remplissage ; un membre déjà dans un groupe est refusé.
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
POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "name": "p10a-{{newUuid}}", "usageAlert": null, "file": { "path": "p10a-{{newUuid}}" } }
HTTP 201
[Captures]
a: jsonpath "$.name"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "group", "name": "p10g-{{newUuid}}", "usageAlert": null, "group": { "members": ["{{a}}", "demo-m1"], "spreadRule": "rotate" } }
HTTP *
[Asserts]
status >= 400
status < 500

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "group", "name": "p10g-{{newUuid}}", "usageAlert": null, "group": { "members": ["{{a}}"], "spreadRule": "rotate" } }
HTTP 201
[Captures]
g: jsonpath "$.name"
[Asserts]
jsonpath "$.group.members" count == 1
jsonpath "$.group.spreadRule" == "rotate"

DELETE {{base}}/api/v1/storages/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"

DELETE {{base}}/api/v1/storages/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
