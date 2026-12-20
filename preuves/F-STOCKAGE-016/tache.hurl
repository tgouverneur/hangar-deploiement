# F-STOCKAGE-016 : tâche « Storage - purge deleted files » sur un stockage : créée, lancée, réussie.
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
POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "blobstore.compact", "name": "p-blobstore.compact-{{newUuid}}", "enabled": true, "properties": { "blobstoreName": "demo-m2" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.kindLabel" == "Storage - purge deleted files"

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"

GET {{base}}/api/v1/tasks/{{id}}
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
