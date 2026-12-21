# F-CONTENU-089 : poser ou retirer une étiquette sans le droit (écrite par la vérification CONTENU, rattrapage E) :
# un compte qui n'a que tags:read reçoit 403 auth.forbidden à la pose comme au retrait, et le composant ne porte pas
# l'étiquette ; un compte qui a tags:write mais ne voit pas le dépôt ne touche à rien (aucun composant choisi, matched 0),
# rien n'est étiqueté (l'étiquette ne se pose que sur les composants visibles par l'appelant). « write » n'est pas une action
# d'un privilège « application » : tags:write se donne par un privilège « wildcard » ou par tags:* (RG-CONTENU-127) ; ici tags:*.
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
maven2.artifactId: preuve-tag-interdit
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

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tags-read-{{newUuid}}", "description": "preuve", "type": "application", "properties": {"domain": "tags", "actions": ["read"]}}
HTTP 201
[Captures]
p_lire: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-tags-write-{{newUuid}}", "description": "preuve", "type": "application", "properties": {"domain": "tags", "actions": ["*"]}}
HTTP 201
[Captures]
p_ecrire: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-tags-l-{{newUuid}}", "name": "Preuve tags l {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p_lire}}", "hangar-search-read", "hangar-repository-view-*-*-*"], "roles": []}
HTTP 201
[Captures]
r_lire: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-tags-e-{{newUuid}}", "name": "Preuve tags e {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p_ecrire}}", "hangar-search-read"], "roles": []}
HTTP 201
[Captures]
r_ecrire: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecteur", "email": "preuve-tags-l@example.org", "status": "active", "password": "preuve-preuve-tags-l", "roles": ["{{r_lire}}"]}
HTTP 201
[Captures]
u_lire: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Aveugle", "email": "preuve-tags-e@example.org", "status": "active", "password": "preuve-preuve-tags-e", "roles": ["{{r_ecrire}}"]}
HTTP 201
[Captures]
u_ecrire: jsonpath "$.userId"

POST {{base}}/api/v1/tags/{{t}}/components?repository={{n}}
[BasicAuth]
{{u_lire}}: preuve-preuve-tags-l
[Options]
retry: 20
retry-interval: 300
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

DELETE {{base}}/api/v1/tags/{{t}}/components?repository={{n}}
[BasicAuth]
{{u_lire}}: preuve-preuve-tags-l
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/tags/{{t}}/components?format=maven2&maven.artifactId=preuve-tag-interdit
[BasicAuth]
{{u_ecrire}}: preuve-preuve-tags-e
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.matched" == 0
jsonpath "$.changed" == 0

GET {{base}}/api/v1/search/components?tag={{t}}
HTTP 200
[Asserts]
jsonpath "$.items" count == 0

DELETE {{base}}/api/v1/security/users/local/{{u_lire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u_ecrire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_lire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_ecrire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p_lire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p_ecrire}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/tags/{{t}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
