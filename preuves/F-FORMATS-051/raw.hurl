# F-FORMATS-051 : raw hosted : envoi, lecture, remplacement (ALLOW), suppression ; le fichier envoyé est dans le parcours et
# la recherche (un seul contenu, vérification de la vague 3), et en sort à la suppression.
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

PUT {{base}}/repository/{{n}}/docs/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
un
```
HTTP 201

PUT {{base}}/repository/{{n}}/docs/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
deux
```
HTTP 201

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "deux\n"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "a.txt"

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[*].path" contains "/docs/a.txt"

DELETE {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
