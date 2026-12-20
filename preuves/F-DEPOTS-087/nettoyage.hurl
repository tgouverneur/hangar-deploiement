# F-DEPOTS-087 : la tâche système « Repository cleanup » applique les politiques des dépôts : une politique raw « motif
# .*a\.txt » sur un dépôt où un client a déposé a.txt et b.txt : après la tâche, a.txt n'est plus servi, b.txt l'est encore.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/cleanup-policies
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "criteria": {"fileNamePattern": ".*a\\.txt"}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}, "cleanup": {"policyNames": ["{{p}}"]}}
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
a
```
HTTP 201

PUT {{base}}/repository/{{n}}/docs/b.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
b
```
HTTP 201

GET {{base}}/api/v1/tasks?kind=repository.cleanup
HTTP 200
[Captures]
t: jsonpath "$.items[0].id"

POST {{base}}/api/v1/tasks/{{t}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/repository/{{n}}/docs/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 60
retry-interval: 500
HTTP 404

GET {{base}}/repository/{{n}}/docs/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "b"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/cleanup-policies/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
