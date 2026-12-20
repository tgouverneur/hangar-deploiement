# F-STOCKAGE-031 : API, supprimer un stockage : inutilisé, supprimé ; membre d'un groupe : refusé (409).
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
{ "kind": "file", "name": "p31-{{newUuid}}", "usageAlert": null, "file": { "path": "p31-{{newUuid}}" } }
HTTP 201
[Captures]
nom: jsonpath "$.name"

DELETE {{base}}/api/v1/storages/demo-m1
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/storages/{{nom}}
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"
