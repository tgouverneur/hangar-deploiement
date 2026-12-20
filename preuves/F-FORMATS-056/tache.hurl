# F-FORMATS-056 : tâche « Maven: delete unused snapshots » : un instantané utilisé aujourd'hui n'est pas supprimé
# (dernier usage : 1 jour) ; la tâche réussit.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "maven": {"versionPolicy": "SNAPSHOT", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0-SNAPSHOT/preuve-1.0-20261219.101530-1.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>1.0-SNAPSHOT</version></project>
```
HTTP 201

GET {{base}}/repository/{{n}}/com/example/preuve/1.0-SNAPSHOT/preuve-1.0-20261219.101530-1.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.delete-unused-snapshots", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{n}}", "lastUsed": "1"}, "frequency": {"kind": "on-demand"}}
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

GET {{base}}/api/v1/search/components?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
