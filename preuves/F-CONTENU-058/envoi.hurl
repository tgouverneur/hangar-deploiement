# F-CONTENU-058 : API d'envoi d'un composant (multipart) : raw et maven2 → 201 ; pas multipart → 400 ; dépôt absent → 422 ;
# un groupe refuse (400). Le fichier envoyé est servi sur /repository/.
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

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "preuve a\n"

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
{"a": 1}
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.upload.not-multipart"

POST {{base}}/api/v1/components
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
HTTP 422
[Asserts]
jsonpath "$.code" == "contenu.repository.required"

POST {{base}}/api/v1/components?repository=demo-maven-group
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: a.txt
HTTP 400

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
