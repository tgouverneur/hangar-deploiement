# F-DEPOTS-131 : privilèges par défaut d'un dépôt : créés avec lui (vue et administration, par action), retirés avec lui.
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

GET {{base}}/api/v1/security/privileges?q={{n}}&size=100
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "hangar-repository-view-raw-{{n}}-read"
jsonpath "$.items[*].name" contains "hangar-repository-admin-raw-{{n}}-*"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/privileges?q={{n}}&size=100
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items" count == 0
