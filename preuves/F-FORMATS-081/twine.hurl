# F-FORMATS-081 : pypi hosted, envoi (API d'envoi historique, comme twine upload) : 200 ; empreinte fausse → 400 ; même
# fichier une seconde fois (écriture unique) → 400. Le paquet est dans la recherche (un seul contenu).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "pypi", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/repository/{{n}}/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
[MultipartFormData]
\:action: file_upload
protocol_version: 1
name: Preuve_Pkg
version: 1.0
metadata_version: 2.1
filetype: bdist_wheel
pyversion: py3
requires_python: >=3.9
sha256_digest: 666e55c668e08dbb1735d4d5a726228d9472b090a00452899e2b10dec20fd5e7
content: file,preuve_pkg-1.0-py3-none-any.whl; application/octet-stream
HTTP 200

POST {{base}}/repository/{{n}}/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[MultipartFormData]
\:action: file_upload
protocol_version: 1
name: Preuve_Pkg
version: 2.0
metadata_version: 2.1
filetype: bdist_wheel
pyversion: py3
requires_python: >=3.9
sha256_digest: 00b430811551134523ddd8e7ae29aabbb45b265df53238b44791758cf75ac240
content: file,preuve_pkg-2.0-py3-none-any.whl; application/octet-stream
HTTP 400
[Asserts]
body == "The digest supplied does not match the uploaded file"

POST {{base}}/repository/{{n}}/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[MultipartFormData]
\:action: file_upload
protocol_version: 1
name: Preuve_Pkg
version: 1.0
metadata_version: 2.1
filetype: bdist_wheel
pyversion: py3
requires_python: >=3.9
sha256_digest: 666e55c668e08dbb1735d4d5a726228d9472b090a00452899e2b10dec20fd5e7
content: file,preuve_pkg-1.0-py3-none-any.whl; application/octet-stream
HTTP 400
[Asserts]
body contains "cannot be overwritten"

GET {{base}}/api/v1/search/components?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[0].format" == "pypi"
jsonpath "$.items[0].version" == "1.0"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
