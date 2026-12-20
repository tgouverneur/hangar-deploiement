# F-FORMATS-022 : maven hosted, envoi : PUT d'un artefact → 201 ; ses quatre empreintes (md5, sha1, sha256, sha512) sont
# calculées à l'enregistrement (lues dans la recherche, et ETag = SHA-1) ; en validation stricte, une somme envoyée qui n'est pas une empreinte est refusée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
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
header "ETag" == "\"0281d9cd31cae303a1a07bfc7ae9bf5c1df27327\""

GET {{base}}/api/v1/search/assets?repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[0].checksum.sha1" == "0281d9cd31cae303a1a07bfc7ae9bf5c1df27327"
jsonpath "$.items[0].checksum.md5" matches /^[0-9a-f]{32}$/
jsonpath "$.items[0].checksum.sha256" matches /^[0-9a-f]{64}$/
jsonpath "$.items[0].checksum.sha512" matches /^[0-9a-f]{128}$/

PUT {{base}}/repository/{{n}}/com/example/preuve/1.0/preuve-1.0.pom.sha1
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
pas une somme
```
HTTP 400

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
