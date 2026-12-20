# F-FORMATS-087 : helm group : index.yaml fusionné des membres (deux versions de deux membres) ; envoi refusé (lecture seule).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "helm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
a: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "helm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
b: jsonpath "$.name"

POST {{base}}/repository/{{a}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
file,preuve-chart-0.1.0.tgz;
HTTP 201

POST {{base}}/repository/{{b}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
file,preuve-chart-0.2.0.tgz;
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "helm", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{a}}", "{{b}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/index.yaml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
body contains "version: 0.1.0"
body contains "version: 0.2.0"

POST {{base}}/repository/{{g}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,preuve-chart-0.1.0.tgz;
HTTP 405

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{b}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
