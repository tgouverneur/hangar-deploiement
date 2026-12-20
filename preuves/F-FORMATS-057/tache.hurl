# F-FORMATS-057 : tâche « Maven: rebuild repository metadata » : un dépôt où le client n'a envoyé que des POM (pas de
# maven-metadata.xml) ; après la tâche, maven-metadata.xml liste les deux versions.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>1.0</version><packaging>jar</packaging><name>Preuve</name></project>
```
HTTP 201

PUT {{base}}/repository/{{n}}/com/example/preuve/2.0/preuve-2.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>2.0</version><packaging>jar</packaging><name>Preuve</name></project>
```
HTTP 201

GET {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "maven.rebuild-metadata", "name": "Preuve {{newUuid}}", "enabled": true, "notifyOn": "failure", "properties": {"repositoryName": "{{n}}"}, "frequency": {"kind": "on-demand"}}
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

GET {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<version>1.0</version>"
body contains "<version>2.0</version>"

DELETE {{base}}/api/v1/tasks/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
