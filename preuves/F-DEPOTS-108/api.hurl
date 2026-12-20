# F-DEPOTS-108 : API, invalider les caches : proxy → 204 ; hosted → 400.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories/demo-proxy/clear-caches
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/repositories/demo-raw/clear-caches
X-XSRF-TOKEN: {{xsrf}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "depots.repository.no-cache"
