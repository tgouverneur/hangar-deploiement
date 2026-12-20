# F-CONTENU-015 : contenu d'un dépôt en HTML (liste simple) : dossiers, puis fichiers avec leur lien de téléchargement.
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

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: a.txt
HTTP 201

GET {{base}}/api/v1/listing/{{n}}
HTTP 200
[Asserts]
header "Content-Type" contains "text/html"
body contains "?path=docs/"

GET {{base}}/api/v1/listing/{{n}}?path=docs/
HTTP 200
[Asserts]
body contains "{{base}}/repository/{{n}}/docs/a.txt"
body contains "Up one level"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
