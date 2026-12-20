# F-FORMATS-080 : pypi hosted, lecture (pip install, pip download) : index simple HTML et JSON (PEP 503, 691), nom
# normalisé (redirection 301), fichier téléchargé avec son empreinte.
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

GET {{base}}/repository/{{n}}/simple/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "/simple/preuve-pkg/"

GET {{base}}/repository/{{n}}/simple/preuve-pkg/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve_pkg-1.0-py3-none-any.whl#sha256=666e55c668e08dbb1735d4d5a726228d9472b090a00452899e2b10dec20fd5e7"
body contains "data-requires-python=\"&gt;=3.9\""

GET {{base}}/repository/{{n}}/simple/preuve-pkg/
Accept: application/vnd.pypi.simple.v1+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/vnd.pypi.simple.v1+json"
jsonpath "$.files[0].hashes.sha256" == "666e55c668e08dbb1735d4d5a726228d9472b090a00452899e2b10dec20fd5e7"

GET {{base}}/repository/{{n}}/simple/Preuve_Pkg
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 301
[Asserts]
header "Location" contains "/simple/preuve-pkg/"

GET {{base}}/repository/{{n}}/packages/preuve-pkg/1.0/preuve_pkg-1.0-py3-none-any.whl
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,666e55c668e08dbb1735d4d5a726228d9472b090a00452899e2b10dec20fd5e7;

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
