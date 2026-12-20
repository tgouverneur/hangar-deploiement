# F-CONTENU-065 : tâche « Rebuild browse tree » : réussit ; l'arbre du dépôt montre son contenu (c'est elle qui a rendu
# l'arbre du contenu repris par la migration V13 à la vérification de la vague 3).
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
a
```
HTTP 201

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "create.browse.nodes", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": ["{{n}}"]}, "frequency": {"kind": "on-demand"}}
HTTP 201
[Captures]
t: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{t}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200

GET {{base}}/api/v1/tasks/{{t}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "a.txt"

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
