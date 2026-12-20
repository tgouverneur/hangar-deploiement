# F-FORMATS-027 : validation d'une métadonnée envoyée : illisible ou incohérente avec son chemin → 400.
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

PUT {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<metadata><groupId>com.autre</groupId><artifactId>preuve</artifactId></metadata>
```
HTTP 400
[Asserts]
body contains "com.autre"

PUT {{base}}/repository/{{n}}/com/example/preuve/maven-metadata.xml
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
pas du xml
```
HTTP 400
[Asserts]
body contains "maven-metadata.xml"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
