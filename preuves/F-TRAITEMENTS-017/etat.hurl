# F-TRAITEMENTS-017 : dernier état d'exécution : jamais lancée → null ; après un lancement : état final, début, durée,
# dans la fiche et dans la liste.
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
{
  "kind": "blobstore.delete-temp-files",
  "name": "p17-{{newUuid}}",
  "enabled": true,
  "properties": { "blobstoreName": "default", "daysOlderThan": "0" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.name"
[Asserts]
jsonpath "$.lastRun" == null
jsonpath "$.state" == "scheduled"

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
jsonpath "$.lastRun.startedAt" isIsoDate
jsonpath "$.lastRun.durationMs" >= 0
jsonpath "$.state" == "scheduled"

GET {{base}}/api/v1/tasks?q={{nom}}
HTTP 200
[Asserts]
jsonpath "$.items[0].lastRun.outcome" == "succeeded"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
