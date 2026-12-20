# F-CONTENU-059 : API des fichiers : lister par dépôt (sommes, adresse de téléchargement à l'adresse de la pile), lire,
# supprimer (puis 404 sur /repository/).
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

GET {{base}}/api/v1/assets?repository={{n}}
HTTP 200
[Captures]
a: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items[0].path" == "/docs/a.txt"
jsonpath "$.items[0].downloadUrl" == "{{base}}/repository/{{n}}/docs/a.txt"
jsonpath "$.items[0].checksum.sha1" exists

GET {{base}}/api/v1/assets/{{a}}
HTTP 200
[Asserts]
jsonpath "$.path" == "/docs/a.txt"

DELETE {{base}}/api/v1/assets/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
