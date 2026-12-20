# F-TRAITEMENTS-015 : exécution planifiée : une tâche « cron » chaque minute part toute seule (dernier résultat posé
# sans « Start now ») ; sa prochaine exécution avance. Attente bornée à 75 s.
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
  "name": "p15-{{newUuid}}",
  "enabled": true,
  "properties": { "blobstoreName": "default" },
  "frequency": { "kind": "cron", "cronExpression": "0 * * * * ?", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"
prochaine: jsonpath "$.nextRunAt"
[Asserts]
jsonpath "$.nextRunAt" matches /T\d\d:\d\d:00Z$/
jsonpath "$.lastRun" == null

GET {{base}}/api/v1/tasks/{{id}}
[Options]
retry: 75
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"
jsonpath "$.nextRunAt" != "{{prochaine}}"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
