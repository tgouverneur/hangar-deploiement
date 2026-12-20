# F-DEPOTS-107 : API, reconstruire l'index de recherche : 202 et l'identifiant de la tâche lancée ; un groupe → 400.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/repositories/{{n}}/rebuild-index
X-XSRF-TOKEN: {{xsrf}}
HTTP 202
[Captures]
t: jsonpath "$.taskId"
[Asserts]
jsonpath "$.taskId" exists

GET {{base}}/api/v1/tasks/{{t}}
HTTP 200
[Asserts]
jsonpath "$.kind" == "repository.rebuild-index"

POST {{base}}/api/v1/repositories/maven-public/rebuild-index
X-XSRF-TOKEN: {{xsrf}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "depots.repository.no-search-index"

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
