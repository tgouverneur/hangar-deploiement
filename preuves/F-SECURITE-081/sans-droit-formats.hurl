# F-SECURITE-081 : essais obligatoires de Q-CONTENU-008 (RG-SECURITE-143) pour les opérations de FORMATS dont le x-droit garde
# une variable que l'adresse ne donne pas (le format d'un dépôt /repository/{repository}/…, le dépôt d'un /v2/ docker choisi
# par le port) : un appelant qui a des droits ailleurs seulement (tous les dépôts maven2) reçoit 403 ou 404 (le module refait
# le contrôle exact) ; un appelant sans aucun droit qui corresponde (search:read seulement) reçoit 403 ; rien n'est lu ni écrit.
# Les opérations de CONTENU ont les leurs (F-CONTENU-0xx/sans-droit.hurl, rattrapage A).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "docker": {}}
HTTP 201
[Captures]
d: jsonpath "$.name"
p: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

PUT {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 20
retry-interval: 300
```
contenu protégé
```
HTTP 201
[Asserts]
status == 201

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
body == "{}"

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 202
[Captures]
envoi: header "Location"
[Asserts]
header "Docker-Upload-UUID" exists

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-ailleurs-{{newUuid}}", "name": "Preuve ailleurs {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-view-maven2-*-*", "hangar-search-read"], "roles": []}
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
# Droits ailleurs seulement : 403 ou 404, rien n'est montré ni écrit.
GET {{base}}/repository/{{n}}/
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

GET {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

HEAD {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

PUT {{base}}/repository/{{n}}/docs/autre.txt
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
```
écrit sans droit
```
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

DELETE {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

POST {{base}}/repository/{{n}}/
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: autre2.txt
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

HEAD http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
Content-Type: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

HEAD http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

PATCH http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}
Content-Type: application/octet-stream
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}?digest=sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP *
[Asserts]
status >= 403
status <= 404
body not contains "contenu protégé"

# Aucun droit qui corresponde : 403.
GET {{base}}/repository/{{n}}/
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

GET {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

HEAD {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

PUT {{base}}/repository/{{n}}/docs/autre.txt
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
```
écrit sans droit
```
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

DELETE {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

POST {{base}}/repository/{{n}}/
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
[MultipartFormData]
raw.directory: docs
raw.asset1: file,a.txt; text/plain
raw.asset1.filename: autre2.txt
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

HEAD http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/latest
Content-Type: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

HEAD http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

PATCH http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}
Content-Type: application/octet-stream
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}?digest=sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
[BasicAuth]
{{u_nul}}: preuve-preuve-nul
HTTP *
[Asserts]
status == 403
body not contains "contenu protégé"

# Rien n'a été écrit ni supprimé.
GET {{base}}/repository/{{n}}/docs/secret.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "contenu protégé"

GET {{base}}/repository/{{n}}/docs/autre.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
status == 404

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

DELETE {{base}}/api/v1/repositories/{{d}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
