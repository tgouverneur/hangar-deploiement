# F-CONTENU-047 : moteur de recherche SQL : joker final (« preuve-jok* »), critère de format, filtre des droits (un utilisateur
# d'essai dont le rôle n'a aucun privilège de dépôt ne trouve rien).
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
maven2.artifactId: preuve-joker-lib
maven2.version: 1.0
maven2.generate-pom: true
maven2.asset1: file,lib.jar; application/java-archive
maven2.asset1.extension: jar
HTTP 201

GET {{base}}/api/v1/search/components?repository={{n}}&maven.artifactId=preuve-jok*
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

GET {{base}}/api/v1/search/components?repository={{n}}&format=raw
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

GET {{base}}/api/v1/search/components?repository={{n}}&maven.artifactId=*lib
HTTP 400

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-sans-depot-{{newUuid}}", "name": "Preuve sans depot {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["demo-deploy"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Recherche", "email": "preuve-recherche@example.org", "status": "active", "password": "preuve-mdp-recherche-2026", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

GET {{base}}/api/v1/search/components?q=preuve-joker-lib
[BasicAuth]
{{u}}: preuve-mdp-recherche-2026
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].repository" not contains "{{n}}"

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
