# F-CONTENU-060 : API de recherche de composants : par mot, par dépôt et format, par coordonnées maven ; rien → liste vide.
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
maven2.artifactId: preuve-cherche
maven2.version: 3.1
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

GET {{base}}/api/v1/search/components?repository={{n}}&maven.artifactId=preuve-cherche
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].version" == "3.1"

GET {{base}}/api/v1/search/components?q=preuve-cherche&repository={{n}}
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "preuve-cherche"

GET {{base}}/api/v1/search/components?repository={{n}}&maven.artifactId=absent-preuve
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
