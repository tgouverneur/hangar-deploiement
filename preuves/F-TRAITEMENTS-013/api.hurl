# F-TRAITEMENTS-013 : API, lancer une tâche : elle s'exécute (dernier résultat « succeeded ») ; sans jeton anti-CSRF : refus.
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
  "kind": "blobstore.metrics.reconcile",
  "name": "p13-{{newUuid}}",
  "enabled": true,
  "properties": { "blobstoreName": "default" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{id}}/run
HTTP 403
[Asserts]
header "Content-Type" contains "application/problem+json"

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
jsonpath "$.lastRun.durationMs" >= 0

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
