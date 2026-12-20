# F-FORMATS-018 : résolution dans un groupe : membres dans l'ordre, le premier qui a le fichier le sert.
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

PUT {{base}}/repository/{{h1}}/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
premier
```
HTTP 201

PUT {{base}}/repository/{{h2}}/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
second
```
HTTP 201

PUT {{base}}/repository/{{h2}}/b.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
seulement second
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "group": {"memberNames": ["{{h1}}", "{{h2}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
body == "premier\n"

GET {{base}}/repository/{{g}}/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "seulement second\n"

GET {{base}}/repository/{{g}}/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
