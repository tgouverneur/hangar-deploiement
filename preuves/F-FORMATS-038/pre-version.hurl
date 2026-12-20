# F-FORMATS-038 : pré-version maven pour le nettoyage : un instantané déposé par un client est retenu par « Pre-releases
# and snapshots », pas par « Releases ».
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

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "{{n}}", "format": "maven2", "criteria": {"releaseType": "prereleases", "fileNamePattern": ".*"}}
HTTP 200
[Asserts]
jsonpath "$.total" == 1

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "{{n}}", "format": "maven2", "criteria": {"releaseType": "releases", "fileNamePattern": ".*"}}
HTTP 200
[Asserts]
jsonpath "$.total" == 0

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
