# F-FORMATS-026 : maven, Content-Disposition : ATTACHMENT → « attachment » au téléchargement.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "ATTACHMENT"}}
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

GET {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Disposition" contains "attachment"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
