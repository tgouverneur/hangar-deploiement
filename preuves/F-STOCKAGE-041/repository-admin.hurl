# F-STOCKAGE-041 : listes de choix des stockages pour un utilisateur qui n'a qu'un droit repository-admin (RG-STOCKAGE-073) :
# « all », « all-with-any » et « non-group-with-any » lui sont rendues (API /storage-choices et listes de formulaire
# /choices/storages) ; « groupable » et « groups » lui sont refusées, 403. Sans aucun droit qui corresponde (recherche seule) :
# 403 partout. Le détail des stockages (/storages) reste refusé à celui qui n'a que repository-admin.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-repo-admin-{{newUuid}}", "name": "Preuve repository-admin {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-admin-raw-demo-docs-read"], "roles": []}
HTTP 201
[Captures]
r_admin: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-nul-{{newUuid}}", "name": "Preuve nul {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-search-read"], "roles": []}
HTTP 201
[Captures]
r_nul: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Admin", "email": "preuve-admin@example.org", "status": "active", "password": "preuve-preuve-admin", "roles": ["{{r_admin}}"]}
HTTP 201
[Captures]
u_admin: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Nul", "email": "preuve-nul@example.org", "status": "active", "password": "preuve-preuve-nul", "roles": ["{{r_nul}}"]}
HTTP 201
[Captures]
u_nul: jsonpath "$.userId"

GET {{base}}/api/v1/storage-choices?variant=all
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 200
[Asserts]
jsonpath "$.items[?(@.value == 'default')]" count == 1

GET {{base}}/api/v1/storage-choices?variant=all-with-any
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 200
[Asserts]
jsonpath "$.items[0].value" == "*"
jsonpath "$.items[?(@.value == 'default')]" count == 1

GET {{base}}/api/v1/storage-choices?variant=non-group-with-any
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 200
[Asserts]
jsonpath "$.items[0].value" == "*"
jsonpath "$.items[?(@.value == 'demo-group')]" count == 0

GET {{base}}/api/v1/choices/storages?variant=all
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 200
[Asserts]
jsonpath "$[?(@.id == 'default')]" count == 1

GET {{base}}/api/v1/storage-choices?variant=groupable
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/storage-choices?variant=groups
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/storages
[BasicAuth]
{{u_admin}}: preuve-preuve-admin
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/storage-choices?variant=all
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/choices/storages?variant=all
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

DELETE {{base}}/api/v1/security/users/local/{{u_admin}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/users/local/{{u_nul}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
