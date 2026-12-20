# F-TRAITEMENTS-011 : API, lister les tâches, filtrées par type ; une tâche créée y apparaît, puis est supprimée.
GET {{base}}/api/v1/tasks
HTTP 401
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.code" == "auth.required"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{
  "kind": "blobstore.compact",
  "name": "p11-{{newUuid}}",
  "enabled": true,
  "properties": { "blobstoreName": "default" },
  "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"
nom: jsonpath "$.name"

GET {{base}}/api/v1/tasks?kind=blobstore.compact&size=100
HTTP 200
[Asserts]
jsonpath "$.items[*].kind" not includes "blobstore.delete-temp-files"
jsonpath "$.items[*].name" includes "{{nom}}"
jsonpath "$.page.totalElements" >= 1

GET {{base}}/api/v1/tasks?kind=blobstore.metrics.reconcile&size=100
HTTP 200
[Asserts]
jsonpath "$.items[*].name" not includes "{{nom}}"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
