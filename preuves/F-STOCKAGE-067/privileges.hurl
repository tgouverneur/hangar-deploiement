# F-STOCKAGE-067 : privilèges par défaut des stockages (hangar-blobstores-*, RG-STOCKAGE-098) : « all », create, read,
# update, delete, chacun avec la lecture, intégrés. Leur effet : avec hangar-blobstores-update, un utilisateur modifie un
# stockage mais ne le supprime pas (403) ; avec hangar-blobstores-delete, il le supprime mais ne le modifie pas (403).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/security/privileges?q=hangar-blobstores
HTTP 200
[Asserts]
jsonpath "$.items[?(@.properties.domain == 'blobstores')]" count == 5
jsonpath "$.items[?(@.name == 'hangar-blobstores-all')].permission" nth 0 == "blobstores:*"
jsonpath "$.items[?(@.name == 'hangar-blobstores-create')].permission" nth 0 == "blobstores:create,read"
jsonpath "$.items[?(@.name == 'hangar-blobstores-read')].permission" nth 0 == "blobstores:read"
jsonpath "$.items[?(@.name == 'hangar-blobstores-update')].permission" nth 0 == "blobstores:update,read"
jsonpath "$.items[?(@.name == 'hangar-blobstores-delete')].permission" nth 0 == "blobstores:delete,read"
jsonpath "$.items[?(@.builtIn == false)]" count == 0
jsonpath "$.items" count == 5

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p67-{{newUuid}}", "usageAlert": null, "file": {"path": "p67-{{newUuid}}"}}
HTTP 201
[Captures]
nom: jsonpath "$.name"
chemin: jsonpath "$.file.path"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-maj-st-{{newUuid}}", "name": "Preuve maj stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-update"], "roles": []}
HTTP 201
[Captures]
r_maj: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-sup-st-{{newUuid}}", "name": "Preuve suppression stockages {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-blobstores-delete"], "roles": []}
HTTP 201
[Captures]
r_sup: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Maj", "email": "preuve-maj@example.org", "status": "active", "password": "preuve-preuve-maj", "roles": ["{{r_maj}}"]}
HTTP 201
[Captures]
u_maj: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Sup", "email": "preuve-sup@example.org", "status": "active", "password": "preuve-preuve-sup", "roles": ["{{r_sup}}"]}
HTTP 201
[Captures]
u_sup: jsonpath "$.userId"

DELETE {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u_maj}}: preuve-preuve-maj
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

PUT {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u_maj}}: preuve-preuve-maj
[Options]
retry: 10
retry-interval: 500
{"kind": "file", "usageAlert": {"kind": "usedSpace", "limitBytes": 2097152}, "file": {"path": "{{chemin}}"}}
HTTP 200
[Asserts]
jsonpath "$.usageAlert.limitBytes" == 2097152

PUT {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u_sup}}: preuve-preuve-sup
{"kind": "file", "usageAlert": null, "file": {"path": "{{chemin}}"}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

DELETE {{base}}/api/v1/storages/{{nom}}
[BasicAuth]
{{u_sup}}: preuve-preuve-sup
[Options]
retry: 10
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/storages/{{nom}}
[Options]
retry: 10
retry-interval: 500
HTTP 404
[Asserts]
bytes count >= 0

DELETE {{base}}/api/v1/security/users/local/{{u_maj}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/users/local/{{u_sup}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
