# F-DEPOTS-123 (RG-DEPOTS-117, RG-CONTENU-036) : capacité « Browse tree pruning ». « Remove empty folders » décoché : le dossier
# vidé reste dans l'arbre de navigation ; coché avec « Group removals » : le dossier vidé disparaît de l'arbre peu après (au plus
# 2 s pour la grappe, ici attendu 15 s). Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "browse.trim", "properties": {"removeEmptyFolders": "false", "groupRemovals": "false"}}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-trim-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/garde/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
a
```
HTTP 201

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=garde
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "a.txt"

DELETE {{base}}/repository/{{n}}/garde/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/api/v1/browse/repositories/{{n}}/tree
[Options]
delay: 4000
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "garde"

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true, "properties": {"removeEmptyFolders": "true", "groupRemovals": "true"}}
HTTP 200

PUT {{base}}/repository/{{n}}/vide/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
b
```
HTTP 201

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=vide
[Options]
retry: 20
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "b.txt"

DELETE {{base}}/repository/{{n}}/vide/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/api/v1/browse/repositories/{{n}}/tree
[Options]
retry: 30
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.items[*].name" not contains "vide"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
