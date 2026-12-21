# F-FORMATS-068, -069, -070 (même parcours dans les trois dossiers) : cas R76 (Q-FORMATS-008, RG-FORMATS-111,
# E-FORMATS-010). Accès anonyme ACTIF, rôle anonyme qui lit tous les dépôts (hangar-repository-view-*-*-read) : sur le
# port d'un dépôt docker, toute requête /v2/… sans identifiants reçoit 401 UNAUTHORIZED avec le défi Basic (/v2/,
# manifeste, couche, étiquettes, envoi). Avec identifiants : lecteur (lecture des dépôts docker) → tirage 200, envoi 403
# DENIED ; utilisateur sans droit sur docker (maven2 seulement) → 403 DENIED, rien n'est lu. Le dépôt n'est pas trouvé
# sans identifiants : aucune différence entre un nom connu et inconnu.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

# Accès anonyme actif (état de la démonstration, remis tel quel).
PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{"enabled": true, "userId": "anonymous", "realm": "local-authenticating"}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-r76-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "docker": {}}
HTTP 201
[Captures]
n: jsonpath "$.name"
p: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

# Le rôle anonyme lit tout dépôt par /repository/ ; docker ne s'en sert pas.
GET {{base}}/api/v1/security/roles/hangar-anonymous
HTTP 200
[Asserts]
jsonpath "$.privileges" includes "hangar-repository-view-*-*-read"

# Image poussée par l'administrateur (couche, configuration, manifeste).
POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
Content-Type: application/octet-stream
[QueryStringParams]
digest: sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
file,couche.tar.gz;
HTTP 201

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
Content-Type: application/octet-stream
[QueryStringParams]
digest: sha256:bb88ae35c6e92a10cef28c3a52b620d7139dacf9061ed045230704cfff6b93e4
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,config.json;
HTTP 201

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Content-Type: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,manifeste.json;
HTTP 201

# Sans identifiants, accès anonyme actif : 401 partout.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
HTTP 401
[Asserts]
header "WWW-Authenticate" contains "Basic"
header "WWW-Authenticate" contains "realm=\"Hangar\""
header "Docker-Distribution-API-Version" == "registry/2.0"
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
HTTP 401
[Asserts]
header "WWW-Authenticate" contains "Basic"
jsonpath "$.errors[0].code" == "UNAUTHORIZED"
body not contains "sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7"

HEAD http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
HTTP 401
[Asserts]
header "Docker-Content-Digest" not exists

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/inconnue/manifests/1.0
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

# Un lecteur et un utilisateur sans droit sur docker.
POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-lecteur-{{newUuid}}", "name": "Preuve lecteur docker {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-view-docker-*-browse", "hangar-repository-view-docker-*-read"], "roles": []}
HTTP 201
[Captures]
r_lecteur: jsonpath "$.id"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-ailleurs-{{newUuid}}", "name": "Preuve ailleurs {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-repository-view-maven2-*-*"], "roles": []}
HTTP 201
[Captures]
r_ailleurs: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Lecteur", "email": "preuve-lecteur@example.org", "status": "active", "password": "preuve-preuve-lecteur", "roles": ["{{r_lecteur}}"]}
HTTP 201
[Captures]
u_lecteur: jsonpath "$.userId"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-{{newUuid}}", "firstName": "Preuve", "lastName": "Ailleurs", "email": "preuve-ailleurs@example.org", "status": "active", "password": "preuve-preuve-ailleurs", "roles": ["{{r_ailleurs}}"]}
HTTP 201
[Captures]
u_ailleurs: jsonpath "$.userId"

# Lecteur (docker login réussi) : tirage, pas d'envoi.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{u_lecteur}}: preuve-preuve-lecteur
HTTP 200

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{u_lecteur}}: preuve-preuve-lecteur
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "sha256:d83edc0da5ace9fc8dd991d34776e22534fbca5f7d06ee69ca7331db462960cc"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{u_lecteur}}: preuve-preuve-lecteur
HTTP 200
[Asserts]
sha256 == hex,72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7;

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{u_lecteur}}: preuve-preuve-lecteur
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "DENIED"

DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
[BasicAuth]
{{u_lecteur}}: preuve-preuve-lecteur
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "DENIED"

# Sans droit sur docker : rien n'est lu.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "DENIED"
header "Docker-Content-Digest" not exists

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "DENIED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
[BasicAuth]
{{u_ailleurs}}: preuve-preuve-ailleurs
HTTP 403
[Asserts]
jsonpath "$.errors[0].code" == "DENIED"

# L'image est toujours là pour l'administrateur.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.tags" contains "1.0"

DELETE {{base}}/api/v1/security/users/local/{{u_lecteur}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u_ailleurs}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_lecteur}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/roles/{{r_ailleurs}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
