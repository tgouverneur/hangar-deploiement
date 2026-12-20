# F-CONTENU-061 : API de recherche de fichiers : par dépôt et extension maven ; chaque fichier avec ses sommes.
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
maven2.artifactId: preuve-fic
maven2.version: 1.0
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

GET {{base}}/api/v1/search/assets?repository={{n}}&maven.extension=jar
HTTP 200
[Asserts]
jsonpath "$.items[*].path" contains "/com/example/preuve-fic/1.0/preuve-fic-1.0.jar"
jsonpath "$.items[*].path" not contains "/com/example/preuve-fic/1.0/preuve-fic-1.0.pom"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
