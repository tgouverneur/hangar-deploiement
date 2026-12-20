# F-FORMATS-084 : helm hosted, lecture (helm repo add, update, install) : index.yaml liste la chart envoyée et l'adresse
# de son archive ; l'archive est servie. La chart est dans la recherche (un seul contenu).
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

GET {{base}}/repository/{{n}}/index.yaml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "apiVersion: v1"

POST {{base}}/repository/{{n}}/api/charts
Content-Type: application/octet-stream
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
file,preuve-chart-0.1.0.tgz;
HTTP 201

GET {{base}}/repository/{{n}}/index.yaml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve-chart"
body contains "version: 0.1.0"
body contains "preuve-chart-0.1.0.tgz"

GET {{base}}/repository/{{n}}/preuve-chart-0.1.0.tgz
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "gzip"

GET {{base}}/api/v1/search/components?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "preuve-chart"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
