# F-CONTENU-048 : version normalisée : 1.10 vient après 1.9 (tri par version, et « garder la dernière version » du nettoyage
# retient 1.10).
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

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
maven2.groupId: com.example
maven2.artifactId: preuve-ver
maven2.version: 1.9
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
maven2.groupId: com.example
maven2.artifactId: preuve-ver
maven2.version: 1.10
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

POST {{base}}/api/v1/cleanup-previews
X-XSRF-TOKEN: {{xsrf}}
{"repository": "{{n}}", "format": "maven2", "criteria": {"fileNamePattern": ".*", "keepLatestVersions": 1}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].version" == "1.9"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
