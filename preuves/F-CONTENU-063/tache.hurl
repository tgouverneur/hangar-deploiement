# F-CONTENU-063 : tâche « Delete unused proxy components » : sur un proxy dont le fichier vient d'être lu, rien n'est
# supprimé (dernier usage : 1 jour) ; la tâche réussit.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/repository/{{n}}/junit/junit/4.13.2/junit-4.13.2.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "repository.purge-unused", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{n}}", "lastUsed": "1"}, "frequency": {"kind": "on-demand"}}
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

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
