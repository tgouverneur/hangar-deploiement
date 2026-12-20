# F-CONTENU-005, F-CONTENU-002, F-CONTENU-057, F-CONTENU-058 : droits par sélecteur de contenu, contre la pile.
# Q-CONTENU-005 (C96) : un sélecteur « path =^ "/docs/" » montre le dossier docs lui-même, et son détail s'ouvre.
# Q-CONTENU-006 (C97) : dans l'API, un composant est vu dès qu'un de ses fichiers l'est, avec ses seuls fichiers permis ;
# un composant hors sélecteur répond 404.
# Q-CONTENU-007 (C98) : envoi vers un dépôt vu sans droit d'écrire au chemin → 403 contenu.upload.path-forbidden ; vers un
# dépôt invisible (droits ailleurs seulement) → 404 contenu.repository.not-found.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: a.txt
HTTP 201

POST {{base}}/api/v1/components?repository={{n}}
X-XSRF-TOKEN: {{xsrf}}
[MultipartFormData]
raw.directory: bin
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: b.txt
HTTP 201

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=bin
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Captures]
bin: jsonpath "$.items[0].componentId"

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "expression": "path =^ \"/docs/\""}
HTTP 201
[Captures]
sel: jsonpath "$.name"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-sel-{{newUuid}}", "description": "Preuve", "type": "repository-content-selector", "properties": {"contentSelector": "{{sel}}", "format": "raw", "repository": "{{n}}", "actions": ["browse", "read"]}}
HTTP 201
[Captures]
p_sel: jsonpath "$.name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-sel-{{newUuid}}", "name": "Preuve selecteur {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["{{p_sel}}", "hangar-component-upload"], "roles": []}
HTTP 201
[Captures]
r_sel: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-ailleurs-{{newUuid}}", "name": "Preuve ailleurs {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-view-maven2-*-*", "hangar-component-upload"], "roles": []}
HTTP 201
[Captures]
r_ail: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Selecteur", "email": "preuve-selecteur@example.org", "status": "active", "password": "preuve-preuve-selecteur", "roles": ["{{r_sel}}"]}
HTTP 201
[Captures]
u_sel: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Ailleurs", "email": "preuve-ailleurs@example.org", "status": "active", "password": "preuve-preuve-ailleurs", "roles": ["{{r_ail}}"]}
HTTP 201
[Captures]
u_ail: jsonpath "$.userId"

# C96 : la racine ne montre que docs ; le dossier docs s'ouvre et son détail aussi.
GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=%2F
[BasicAuth]
{{u_sel}}: preuve-preuve-selecteur
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].name" == "docs"

GET {{base}}/api/v1/browse/repositories/{{n}}/folder?path=docs
[BasicAuth]
{{u_sel}}: preuve-preuve-selecteur
HTTP 200
[Asserts]
jsonpath "$.path" == "docs"

# C97 : composants vus par leurs fichiers.
GET {{base}}/api/v1/components?repository={{n}}
[BasicAuth]
{{u_sel}}: preuve-preuve-selecteur
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].name" == "docs/a.txt"
jsonpath "$.items[0].assets[*].path" contains "/docs/a.txt"

GET {{base}}/api/v1/components/{{bin}}
[BasicAuth]
{{u_sel}}: preuve-preuve-selecteur
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.component.not-found"

# C98 : le dépôt est vu (sélecteur browse, read) mais l'écriture au chemin n'est pas permise.
POST {{base}}/api/v1/components?repository={{n}}
[BasicAuth]
{{u_sel}}: preuve-preuve-selecteur
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: x.txt
HTTP 403
[Asserts]
jsonpath "$.code" == "contenu.upload.path-forbidden"

POST {{base}}/api/v1/components?repository={{n}}
[BasicAuth]
{{u_ail}}: preuve-preuve-ailleurs
[Options]
retry: 20
retry-interval: 300
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: x.txt
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.repository.not-found"
body not contains "a.txt"

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/security/users/local/{{u_sel}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u_ail}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_sel}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_ail}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/privileges/{{p_sel}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/content-selectors/{{sel}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
