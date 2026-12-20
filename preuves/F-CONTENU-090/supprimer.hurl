# F-CONTENU-090 : API, supprimer une étiquette (Q-CONTENU-002) : 204, puis 404 à la lecture et à une seconde suppression
# (C103) ; le composant qui la portait n'est plus trouvé par la recherche « tag ».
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

POST {{base}}/api/v1/tags
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tag-{{newUuid}}"}
HTTP 201
[Captures]
t: jsonpath "$.name"

POST {{base}}/api/v1/tags/{{t}}/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.changed" == 1

DELETE {{base}}/api/v1/tags/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/tags/{{t}}
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.tag.not-found"

DELETE {{base}}/api/v1/tags/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.tag.not-found"

GET {{base}}/api/v1/components?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
