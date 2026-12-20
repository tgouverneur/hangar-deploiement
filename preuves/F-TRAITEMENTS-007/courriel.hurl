# F-TRAITEMENTS-007 : courriel de fin de tâche : « Success and failure » → un courriel après un lancement réussi,
# lu dans Mailpit ; « Failure only » → aucun après une réussite.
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
DELETE {{mailpit}}/api/v1/search?query=to:preuve-traitements-007@example.org
HTTP 200
[Asserts]
status == 200

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{
  "kind": "blobstore.delete-temp-files", "name": "p7-ok-{{newUuid}}", "enabled": true,
  "notificationEmail": "preuve-traitements-007@example.org", "notifyOn": "failure",
  "properties": { "blobstoreName": "default", "daysOlderThan": "0" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
silencieuse: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{silencieuse}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{silencieuse}}"

GET {{base}}/api/v1/tasks/{{silencieuse}}
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{
  "kind": "blobstore.delete-temp-files", "name": "p7-tout-{{newUuid}}", "enabled": true,
  "notificationEmail": "preuve-traitements-007@example.org", "notifyOn": "success-or-failure",
  "properties": { "blobstoreName": "default", "daysOlderThan": "7" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.notifyOn" == "success-or-failure"

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"

GET {{mailpit}}/api/v1/search?query=to:preuve-traitements-007@example.org
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.messages_count" == 1
jsonpath "$.messages[0].Snippet" contains "{{id}}"
jsonpath "$.messages[0].Snippet" contains "Succeeded"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/tasks/{{silencieuse}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
