# F-FORMATS-052 : raw proxy : un fichier lu sur le distant (Maven Central, D-003) puis servi du cache ; absent du distant → 404.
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
[Asserts]
body contains "<artifactId>junit</artifactId>"

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[*].path" contains "/junit/junit/4.13.2/junit-4.13.2.pom"

GET {{base}}/repository/{{n}}/junit/junit/0.0.0-absent/junit-0.0.0-absent.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
