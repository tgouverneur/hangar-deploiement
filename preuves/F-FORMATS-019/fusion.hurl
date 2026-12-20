# F-FORMATS-019 (même parcours que F-FORMATS-034) : maven group : sert les artefacts de ses membres et fusionne leurs maven-metadata.xml.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h1: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
h2: jsonpath "$.name"

PUT {{base}}/repository/{{h1}}/com/example/preuve/1.0/preuve-1.0.pom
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

PUT {{base}}/repository/{{h2}}/com/example/preuve/2.0/preuve-2.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>2.0</version><packaging>jar</packaging><name>Preuve</name></project>
```
HTTP 201

PUT {{base}}/repository/{{h1}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<metadata><groupId>com.example</groupId><artifactId>preuve</artifactId><versioning><latest>1.0</latest><release>1.0</release><versions><version>1.0</version></versions><lastUpdated>20261219101530</lastUpdated></versioning></metadata>
```
HTTP 201

PUT {{base}}/repository/{{h2}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<metadata><groupId>com.example</groupId><artifactId>preuve</artifactId><versioning><latest>2.0</latest><release>2.0</release><versions><version>2.0</version></versions><lastUpdated>20261219101530</lastUpdated></versioning></metadata>
```
HTTP 201

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{h1}}", "{{h2}}"]}}
HTTP 201
[Captures]
g: jsonpath "$.name"

GET {{base}}/repository/{{g}}/com/example/preuve/2.0/preuve-2.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200

GET {{base}}/repository/{{g}}/com/example/preuve/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<version>1.0</version>"
body contains "<version>2.0</version>"

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{h2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
