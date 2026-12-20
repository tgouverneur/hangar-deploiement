# F-DEPOTS-022 : membres d'un groupe, dans l'ordre : enregistrés et relus dans l'ordre ; un membre inconnu, d'un autre format,
# ou le groupe lui-même (cycle) sont refusés. Le groupe sert le fichier de son premier membre qui l'a.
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
h1: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h2: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h1}}", "{{h2}}"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{g}}
HTTP 200
[Asserts]
jsonpath "$.group.memberNames[0]" == "{{h1}}"
jsonpath "$.group.memberNames[1]" == "{{h2}}"

PUT {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{g}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h2}}", "{{h1}}"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 200
[Asserts]
jsonpath "$.group.memberNames[0]" == "{{h2}}"

PUT {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{g}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h1}}", "inconnu-preuve"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "group.memberNames"

PUT {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{g}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h1}}", "demo-maven"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "group.memberNames"

PUT {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{g}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{g}}"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "group.memberNames"

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
