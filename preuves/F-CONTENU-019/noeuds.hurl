# F-CONTENU-019 : nœuds de l'arbre par format : maven2 rangé par groupe (com/example), artefact et version ; raw par dossiers.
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
maven2.artifactId: preuve-arbre
maven2.version: 1.0
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

GET {{base}}/api/v1/browse/repositories/{{n}}/tree
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "com"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=com/example/preuve-arbre
HTTP 200
[Asserts]
jsonpath "$.items[0].name" == "1.0"
jsonpath "$.items[0].type" == "component"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=com/example/preuve-arbre/1.0
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "preuve-arbre-1.0.jar"
jsonpath "$.items[*].type" contains "asset"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
