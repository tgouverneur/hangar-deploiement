# F-FORMATS-083 : pypi group : index réuni des membres (liens vers le groupe), fichier servi ; envoi → 405 (lecture seule).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "pypi", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
a: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "pypi", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
b: jsonpath "$.name"

POST {{base}}/repository/{{a}}/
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

POST {{base}}/repository/{{b}}/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
[MultipartFormData]
\:action: file_upload
protocol_version: 1
name: Preuve_Pkg
version: 2.0
metadata_version: 2.1
filetype: bdist_wheel
pyversion: py3
requires_python: >=3.9
sha256_digest: b2b430811551134523ddd8e7ae29aabbb45b265df53238b44791758cf75ac240
content: file,preuve_pkg-2.0-py3-none-any.whl; application/octet-stream
HTTP 200

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "pypi", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{a}}", "{{b}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/simple/preuve-pkg/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
body contains "/repository/{{g}}/packages/preuve-pkg/1.0/preuve_pkg-1.0-py3-none-any.whl"
body contains "/repository/{{g}}/packages/preuve-pkg/2.0/preuve_pkg-2.0-py3-none-any.whl"

GET {{base}}/repository/{{g}}/packages/preuve-pkg/2.0/preuve_pkg-2.0-py3-none-any.whl
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

POST {{base}}/repository/{{g}}/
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
HTTP 405
[Asserts]
body == "This group repository is read-only: push to a hosted repository"

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{a}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{b}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
