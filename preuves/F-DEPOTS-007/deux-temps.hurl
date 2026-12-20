# F-DEPOTS-007 : contrôle en deux temps (Q-CONTENU-008, RG-DEPOTS-112, E-DEPOTS-010) : un utilisateur qui n'a de droits
# « Repository settings » que sur un autre dépôt passe le contrôle commun mais pas celui du dépôt : la modification refusé (404 depots.repository.not-editable),
# rien ne change ; sans aucun droit « Repository settings » : 403. Vérification rattrapage A, DEPOTS (2026-12-20).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-cible-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-autre-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
autre: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-autre-{{newUuid}}", "description": "Preuve", "type": "repository-admin", "properties": {"format": "raw", "repository": "{{autre}}", "actions": ["*"]}}
HTTP 201
[Captures]
p: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-vue-{{newUuid}}", "description": "Preuve", "type": "repository-view", "properties": {"format": "*", "repository": "*", "actions": ["*"]}}
HTTP 201
[Captures]
pv: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-autre-{{newUuid}}", "name": "Preuve autre {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p}}"], "roles": []}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-vue-{{newUuid}}", "name": "Preuve vue {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{pv}}"], "roles": []}
HTTP 201
[Captures]
rolev: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-autre-{{newUuid}}", "firstName": "Preuve", "lastName": "Autre", "email": "preuve-autre@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{role}}"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-aucun-{{newUuid}}", "firstName": "Preuve", "lastName": "Aucun", "email": "preuve-aucun@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["{{rolev}}"]}
HTTP 201
[Captures]
v: jsonpath "$.userId"

PUT {{base}}/api/v1/repositories/{{n}}
Content-Type: application/json
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": false, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 404
[Asserts]
jsonpath "$.code" == "depots.repository.not-editable"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.online" == true

GET {{base}}/api/v1/repositories/{{n}}
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 404
[Asserts]
body not contains "\"kind\""

PUT {{base}}/api/v1/repositories/{{n}}
Content-Type: application/json
[BasicAuth]
{{v}}: mot-de-passe-de-preuve
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": false, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.online" == true

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{autre}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{v}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{rolev}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{pv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
