# F-STOCKAGE-032 : état du quota d'un stockage (usage-alert), après pose d'une alerte ; même scénario que F-STOCKAGE-035.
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
