# F-DEPOTS-023 : politiques de nettoyage appliquées à un dépôt : une politique du format (ou de tous les formats) est
# acceptée ; une politique inconnue ou d'un autre format est refusée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/cleanup-policies
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "criteria": {"publishedMoreThanDays": 30}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}, "cleanup": {"policyNames": ["demo-90-jours"]}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.cleanup.policyNames[0]" == "demo-90-jours"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}, "cleanup": {"policyNames": ["{{p}}"]}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "cleanup.policyNames"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}, "cleanup": {"policyNames": ["inconnue-preuve"]}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "cleanup.policyNames"

GET {{base}}/api/v1/cleanup-policy-choices?format=raw
HTTP 200
[Asserts]
body contains "demo-90-jours"
body not contains "{{p}}"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/cleanup-policies/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
