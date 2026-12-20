# F-FORMATS-068 à -071, -073 : docker comme le client docker, sur le port propre du dépôt (RG-FORMATS-007, -111) :
# /v2/ défie un appelant sans identifiants (401 Basic, Q-FORMATS-008) et accepte docker login (200) ; couche poussée en
# deux morceaux (POST, PATCH, PATCH, PUT ?digest), configuration poussée d'un bloc, empreinte fausse refusée
# (DIGEST_INVALID), manifeste Docker V2 schéma 2 poussé (201, Docker-Content-Digest), manifeste vers une couche absente
# refusé (MANIFEST_BLOB_UNKNOWN) ; tirage (manifeste, couche, liste des étiquettes) ; groupe en lecture seule (tirage
# par le groupe, envoi 405 UNSUPPORTED) ; suppression d'une étiquette puis MANIFEST_UNKNOWN. D-023 : l'image est un
# composant de CONTENU. Port de l'hôte : {{docker_prefixe}} (début de la plage publiée / 100) + deux derniers chiffres
# du port interne du dépôt.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "docker": {}}
HTTP 201
[Captures]
n: jsonpath "$.name"
p: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[Options]
retry: 30
retry-interval: 200
HTTP 401
[Asserts]
header "WWW-Authenticate" contains "Basic"
header "Docker-Distribution-API-Version" == "registry/2.0"
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{utilisateur}}: mauvais-mot-de-passe
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "{}"

# Couche en deux morceaux.
POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 202
[Captures]
envoi: header "Location"
[Asserts]
header "Docker-Upload-UUID" exists

PATCH http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi}}
Content-Type: application/octet-stream
Content-Range: 0-69
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,couche.1;
HTTP 202
[Captures]
envoi2: header "Location"
[Asserts]
header "Range" == "0-69"

PATCH http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi2}}
Content-Type: application/octet-stream
Content-Range: 70-138
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,couche.2;
HTTP 202
[Captures]
envoi3: header "Location"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}{{envoi3}}
[QueryStringParams]
digest: sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 201
[Asserts]
header "Docker-Content-Digest" == "sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7"

# Configuration d'un bloc ; empreinte fausse refusée.
POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
Content-Type: application/octet-stream
[QueryStringParams]
digest: sha256:0000000000000000000000000000000000000000000000000000000000000000
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,config.json;
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "DIGEST_INVALID"

POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/uploads/
Content-Type: application/octet-stream
[QueryStringParams]
digest: sha256:bb88ae35c6e92a10cef28c3a52b620d7139dacf9061ed045230704cfff6b93e4
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,config.json;
HTTP 201
[Asserts]
header "Docker-Content-Digest" == "sha256:bb88ae35c6e92a10cef28c3a52b620d7139dacf9061ed045230704cfff6b93e4"

# Manifeste vers une couche absente : refusé ; manifeste complet : 201.
PUT http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/autre/manifests/1.0
Content-Type: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,manifeste.json;
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "MANIFEST_BLOB_UNKNOWN"

PUT http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Content-Type: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
file,manifeste.json;
HTTP 201
[Asserts]
header "Docker-Content-Digest" == "sha256:d83edc0da5ace9fc8dd991d34776e22534fbca5f7d06ee69ca7331db462960cc"

# Tirage.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "sha256:d83edc0da5ace9fc8dd991d34776e22534fbca5f7d06ee69ca7331db462960cc"
header "Content-Type" contains "application/vnd.docker.distribution.manifest.v2+json"
sha256 == hex,d83edc0da5ace9fc8dd991d34776e22534fbca5f7d06ee69ca7331db462960cc;

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/blobs/sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7;

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/tags/list
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.name" == "preuve/app"
jsonpath "$.tags" contains "1.0"

# D-023 : l'image est un composant de CONTENU.
GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "preuve/app"

# Groupe : tirage par le groupe, envoi refusé.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "docker", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["{{n}}"]}, "docker": {}}
HTTP 201
[Captures]
g: jsonpath "$.name"
pg: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

GET http://127.0.0.1:{{docker_prefixe}}{{pg}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "sha256:d83edc0da5ace9fc8dd991d34776e22534fbca5f7d06ee69ca7331db462960cc"

GET http://127.0.0.1:{{docker_prefixe}}{{pg}}/v2/preuve/app/blobs/sha256:72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
sha256 == hex,72a1ae505e8cb67c438a337ccbdce817f442eb061a679093c302e31480ac5ac7;

POST http://127.0.0.1:{{docker_prefixe}}{{pg}}/v2/preuve/app/blobs/uploads/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 405
[Asserts]
jsonpath "$.errors[0].code" == "UNSUPPORTED"

# Suppression de l'étiquette.
DELETE http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 202
[Asserts]
status == 202

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/preuve/app/manifests/1.0
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
jsonpath "$.errors[0].code" == "MANIFEST_UNKNOWN"

DELETE {{base}}/api/v1/repositories/{{g}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
