# F-FORMATS-023 : maven hosted, suppression : DELETE d'un artefact → 204, puis 404 ; la métadonnée de l'artefact est reconstruite sans
# la version supprimée.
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

PUT {{base}}/repository/{{n}}/com/example/preuve/2.0/preuve-2.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve</artifactId><version>2.0</version><packaging>jar</packaging><name>Preuve</name></project>
```
HTTP 201

PUT {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
<metadata><groupId>com.example</groupId><artifactId>preuve</artifactId><versioning><latest>2.0</latest><release>2.0</release><versions><version>1.0</version><version>2.0</version></versions><lastUpdated>20261219101530</lastUpdated></versioning></metadata>
```
HTTP 201

DELETE {{base}}/repository/{{n}}/com/example/preuve/2.0/preuve-2.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 204

GET {{base}}/repository/{{n}}/com/example/preuve/2.0/preuve-2.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

GET {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "<version>1.0</version>"
body not contains "<version>2.0</version>"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
