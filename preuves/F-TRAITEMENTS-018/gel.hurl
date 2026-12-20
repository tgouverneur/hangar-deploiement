# F-TRAITEMENTS-018 : pendant le gel, aucune tâche ne démarre (409 traitements.scheduler.paused) ; après la levée, elle démarre.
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
  "kind": "blobstore.metrics.reconcile", "name": "p18-{{newUuid}}", "enabled": true,
  "properties": { "blobstoreName": "default" }, "frequency": { "kind": "on-demand", "utcOffset": "+00:00" }
}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST {{base}}/api/v1/read-only/freeze
X-XSRF-TOKEN: {{xsrf}}
{ "reason": "preuve 018" }
HTTP 200
[Asserts]
jsonpath "$.frozen" == true

# Le gel est vu par toutes les instances en 5 s au plus (D-009) : on attend 5 s, puis chaque instance le voit (tourniquet).
GET {{base}}/api/v1/status/writable
[Options]
delay: 5000
HTTP 503
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/status/writable
HTTP 503
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "traitements.scheduler.paused"

POST {{base}}/api/v1/read-only/release
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.frozen" == false

# La levée est vue par toutes les instances en 5 s au plus (D-009) : on attend 5 s, puis chaque instance la voit (tourniquet).
GET {{base}}/api/v1/status/writable
[Options]
delay: 5000
HTTP 200
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/status/writable
HTTP 200
[Asserts]
bytes count >= 0

POST {{base}}/api/v1/tasks/{{id}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"

DELETE {{base}}/api/v1/tasks/{{id}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0
