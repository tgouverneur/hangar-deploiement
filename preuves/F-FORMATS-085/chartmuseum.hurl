# F-FORMATS-085 : helm hosted, envoi et suppression par l'API ChartMuseum : POST /api/charts → 201 {"saved": true} ; même
# version → 409 ; DELETE /api/charts/<nom>/<version> → 200, l'archive n'est plus servie.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "helm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/repository/{{n}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
file,preuve-chart-0.1.0.tgz;
HTTP 201
[Asserts]
jsonpath "$.saved" == true

POST {{base}}/repository/{{n}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,preuve-chart-0.1.0.tgz;
HTTP 409

GET {{base}}/repository/{{n}}/preuve-chart-0.1.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

DELETE {{base}}/repository/{{n}}/api/charts/preuve-chart/0.1.0
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.deleted" == true

GET {{base}}/repository/{{n}}/preuve-chart-0.1.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
