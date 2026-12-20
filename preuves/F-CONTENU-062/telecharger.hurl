# F-CONTENU-062 : rechercher et télécharger un seul fichier : redirection 302 vers /repository/ (adresse de la pile), qui le
# sert ; plusieurs fichiers → 400 ; aucun → 404.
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

GET {{base}}/api/v1/search/assets/download?repository={{n}}&name=docs/a.txt
HTTP 302
[Asserts]
header "Location" == "{{base}}/repository/{{n}}/docs/a.txt"

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "preuve a\n"

GET {{base}}/api/v1/search/assets/download?repository=demo-maven
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.search.several-assets"

GET {{base}}/api/v1/search/assets/download?repository={{n}}&name=absent-preuve
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
