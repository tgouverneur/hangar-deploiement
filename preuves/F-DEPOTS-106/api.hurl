# F-DEPOTS-106 : API, supprimer un dépôt : 204, puis 404 ; alice, sans aucun droit
# d'administration des dépôts, reçoit 403 (E-DEPOTS-010).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

DELETE {{base}}/api/v1/repositories/{{n}}
[BasicAuth]
alice: demo-alice-2026
HTTP 403

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/repositories/{{n}}
HTTP 404
[Asserts]
header "Content-Type" contains "json"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
