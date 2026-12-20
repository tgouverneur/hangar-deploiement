# F-FORMATS-021 : maven hosted, lecture : POM, jar, somme et maven-metadata.xml envoyés comme le fait mvn deploy, lus en GET et
# HEAD.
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

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.jar
Content-Type: application/java-archive
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
PKjar
```
HTTP 201

GET {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<artifactId>preuve</artifactId>"

HEAD {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.jar
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Content-Length" exists

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom.sha1
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
0281d9cd31cae303a1a07bfc7ae9bf5c1df27327
```
HTTP 201

GET {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom.sha1
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "0281d9cd31cae303a1a07bfc7ae9bf5c1df27327"

PUT {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<metadata><groupId>com.example</groupId><artifactId>preuve</artifactId><versioning><latest>1.0</latest><release>1.0</release><versions><version>1.0</version></versions><lastUpdated>20261219101530</lastUpdated></versioning></metadata>
```
HTTP 201

GET {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<version>1.0</version>"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
