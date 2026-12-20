# F-CONTENU-057 : API des composants : sans droit sur le dépôt
# Q-CONTENU-008 / RG-CONTENU-131 (essai obligatoire, contenu.yaml « Mandatory test ») : un appelant qui a des droits
# ailleurs seulement (tous les dépôts maven2, comme dev2 du cas C99) reçoit 403 (liste, cas C65) et 404 (lecture, suppression) ; un appelant sans aucun droit
# qui corresponde (search:read seulement) reçoit 403 auth.forbidden ; rien n'est montré ni supprimé.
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

GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Captures]
comp: jsonpath "$.items[?(@.name == 'a.txt')].componentId" nth 0
fic: jsonpath "$.items[?(@.name == 'a.txt')].assetId" nth 0
[Asserts]
jsonpath "$.items[?(@.name == 'a.txt')]" count == 1

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-ailleurs-{{newUuid}}", "name": "Preuve ailleurs {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-view-maven2-*-*", "hangar-search-read", "hangar-component-upload"], "roles": []}
HTTP 201
[Captures]
r_ailleurs: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-nul-{{newUuid}}", "name": "Preuve nul {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-search-read"], "roles": []}
HTTP 201
[Captures]
r_nul: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Ailleurs", "email": "preuve-ailleurs@example.org", "status": "active", "password": "preuve-preuve-ailleurs", "roles": ["{{r_ailleurs}}"]}
HTTP 201
[Captures]
u_ailleurs: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Nul", "email": "preuve-nul@example.org", "status": "active", "password": "preuve-preuve-nul", "roles": ["{{r_nul}}"]}
HTTP 201
[Captures]
u_nul: jsonpath "$.userId"

# Droits ailleurs seulement : le contrôle commun laisse passer, CONTENU refait le contrôle exact.

GET {{base}}/api/v1/components?repository={{n}}
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
[Options]
retry: 20
retry-interval: 300
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
body not contains "a.txt"

GET {{base}}/api/v1/components/{{comp}}
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
[Options]
retry: 20
retry-interval: 300
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.component.not-found"
body not contains "a.txt"

DELETE {{base}}/api/v1/components/{{comp}}
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
[Options]
retry: 20
retry-interval: 300
HTTP 404
[Asserts]
jsonpath "$.code" == "contenu.component.not-found"
body not contains "a.txt"

# Aucun droit qui corresponde : 403 du contrôle commun.

GET {{base}}/api/v1/components?repository={{n}}
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
body not contains "a.txt"

GET {{base}}/api/v1/components/{{comp}}
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
body not contains "a.txt"

DELETE {{base}}/api/v1/components/{{comp}}
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
body not contains "a.txt"

# Rien n'a été supprimé ni ajouté : l'administrateur voit toujours le seul fichier.
GET {{base}}/api/v1/browse/repositories/{{n}}/tree?path=docs
HTTP 200
[Asserts]
jsonpath "$.items" count == 1
jsonpath "$.items[0].name" == "a.txt"

DELETE {{base}}/api/v1/security/users/local/{{u_ailleurs}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u_nul}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_ailleurs}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_nul}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
