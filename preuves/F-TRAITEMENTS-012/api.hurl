# F-TRAITEMENTS-012 : API, lire une tâche (réglages, fréquence, prochaine exécution) ; identifiant inconnu : 404.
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
  "name": "p12-{{newUuid}}",
  "enabled": true,
  "notificationEmail": "ops@example.org",
  "notifyOn": "failure",
  "properties": { "blobstoreName": "default", "daysOlderThan": "3" },
  "frequency": { "kind": "daily", "startAt": "2030-01-02T03:04:00Z", "utcOffset": "+01:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"

GET {{base}}/api/v1/tasks/{{id}}
HTTP 200
[Asserts]
jsonpath "$.kindLabel" == "Storage - delete temporary files"
jsonpath "$.properties.daysOlderThan" == "3"
jsonpath "$.frequency.kind" == "daily"
jsonpath "$.nextRunAt" == "2030-01-02T03:04:00Z"
jsonpath "$.notificationEmail" == "ops@example.org"
jsonpath "$.lastRun" == null
jsonpath "$.kindKnown" == true

GET {{base}}/api/v1/tasks/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
