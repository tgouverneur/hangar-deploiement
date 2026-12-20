# F-STOCKAGE-035 : API, modifier un stockage File : alerte d'usage posée et relue ; F-STOCKAGE-014 : quota souple.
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
{ "kind": "file", "name": "p35-{{newUuid}}", "usageAlert": null, "file": { "path": "p35-{{newUuid}}" } }
HTTP 201
[Captures]
nom: jsonpath "$.name"

PUT {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "file", "usageAlert": { "kind": "usedSpace", "limitBytes": 2097152 }, "file": { "path": "p35-{{newUuid}}" } }
HTTP 200
[Asserts]
jsonpath "$.usageAlert.kind" == "usedSpace"
jsonpath "$.usageAlert.limitBytes" == 2097152

GET {{base}}/api/v1/storages/{{nom}}/usage-alert
HTTP 200
[Asserts]
jsonpath "$" exists

DELETE {{base}}/api/v1/storages/{{nom}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
