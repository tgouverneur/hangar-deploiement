# F-TRAITEMENTS-006 : fréquences d'une tâche : une fois, chaque heure, chaque jour, chaque semaine (jours cochés), chaque mois
# (jours et dernier jour), cron ; prochaine exécution calculée ; cron invalide refusé.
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
{ "kind": "blobstore.metrics.reconcile", "name": "p6-{{newUuid}}", "enabled": true, "properties": { "blobstoreName": "demo-m1" },
  "frequency": { "kind": "weekly", "startAt": "2030-01-07T02:00:00Z", "utcOffset": "+00:00", "daysOfWeek": ["MON", "THU"] } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.frequency.daysOfWeek" count == 2
jsonpath "$.nextRunAt" == "2030-01-07T02:00:00Z"

PUT {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "name": "p6-mensuelle", "enabled": true, "notificationEmail": null, "notifyOn": "failure", "properties": { "blobstoreName": "demo-m1" },
  "frequency": { "kind": "monthly", "startAt": "2030-01-02T03:00:00Z", "utcOffset": "+00:00", "daysOfMonth": [15], "lastDayOfMonth": true } }
HTTP 200
[Asserts]
jsonpath "$.frequency.kind" == "monthly"
jsonpath "$.frequency.lastDayOfMonth" == true
jsonpath "$.nextRunAt" == "2030-01-15T03:00:00Z"

PUT {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "name": "p6-horaire", "enabled": true, "notificationEmail": null, "notifyOn": "failure", "properties": { "blobstoreName": "demo-m1" },
  "frequency": { "kind": "hourly", "startAt": "2030-01-02T03:15:00Z", "utcOffset": "+00:00" } }
HTTP 200
[Asserts]
jsonpath "$.nextRunAt" == "2030-01-02T03:15:00Z"

PUT {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "name": "p6-cron", "enabled": true, "notificationEmail": null, "notifyOn": "failure", "properties": { "blobstoreName": "demo-m1" },
  "frequency": { "kind": "cron", "cronExpression": "pas un cron", "utcOffset": "+00:00" } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" contains "frequency"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
