# F-CONTENU-089 : API, poser une étiquette sur les composants choisis par les critères de la recherche, puis la retirer
# (Q-CONTENU-002) : matched et changed ; reposer ne change rien ; pose sans critère → 400 contenu.tag.criteria-required
# (C102) ; retrait sans critère, ou avec des critères vides → 400 et le composant porte encore l'étiquette ; le format seul
# suffit (C109, Q-CONTENU-009 répondue le 2026-12-21) ; étiquette inconnue → 404 ; la recherche par étiquette trouve le
# composant.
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
maven2.artifactId: preuve-tag-lib
maven2.version: 1.0
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

POST {{base}}/api/v1/tags
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tag-{{newUuid}}"}
HTTP 201
[Captures]
t: jsonpath "$.name"

POST {{base}}/api/v1/tags/{{t}}/components?repository={{n}}&maven.artifactId=preuve-tag-lib
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.tag" == "{{t}}"
jsonpath "$.matched" == 1
jsonpath "$.changed" == 1

POST {{base}}/api/v1/tags/{{t}}/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.matched" == 1
jsonpath "$.changed" == 0

GET {{base}}/api/v1/search/components?tag={{t}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].repository" == "{{n}}"

POST {{base}}/api/v1/tags/{{t}}/components
X-XSRF-TOKEN: {{xsrf}}
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.tag.criteria-required"

POST {{base}}/api/v1/tags/inconnue-{{t}}/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.tag.not-found"

DELETE {{base}}/api/v1/tags/{{t}}/components
X-XSRF-TOKEN: {{xsrf}}
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.tag.criteria-required"
jsonpath "$.detail" == "Give at least one search criterion."

DELETE {{base}}/api/v1/tags/{{t}}/components?repository=&format=
X-XSRF-TOKEN: {{xsrf}}
HTTP 400
[Asserts]
jsonpath "$.code" == "contenu.tag.criteria-required"

GET {{base}}/api/v1/search/components?tag={{t}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/tags/{{t}}/components?format=maven2
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.matched" >= 1
jsonpath "$.changed" == 1

GET {{base}}/api/v1/search/components?tag={{t}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/tags/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
