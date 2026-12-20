# F-FORMATS-053 : raw group : sert les fichiers de ses membres ; refuse l'envoi (lecture seule).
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

PUT {{base}}/repository/{{h1}}/a.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
membre
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "group": {"memberNames": ["{{h1}}"]}}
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
body == "membre\n"

PUT {{base}}/repository/{{g}}/b.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
non
```
HTTP 405

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
