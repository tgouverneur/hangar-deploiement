# F-FORMATS-072 : proxy docker de Docker Hub (registry-1.docker.io, jeton anonyme de auth.docker.io, couches du réseau de
# diffusion : D-003, Q-FORMATS-006) comme docker pull : /v2/ avec identifiants, liste de manifestes de library/hello-world
# demandée avec un Accept par type (comme le client docker), manifeste de la plateforme linux/amd64 par empreinte,
# configuration et couche tirées (empreinte annoncée = empreinte demandée), image visible dans la recherche de CONTENU
# (D-023) ; sans identifiants 401 (R76) ; envoi refusé (proxy en lecture seule).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-dhub-{{newUuid}}", "format": "docker", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "proxy": {"remoteUrl": "https://registry-1.docker.io", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}, "docker": {"index": {"type": "hub", "url": null}, "foreignLayers": null}}
HTTP 201
[Captures]
n: jsonpath "$.name"
p: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/manifests/latest
Accept: application/vnd.oci.image.index.v1+json
Accept: application/vnd.docker.distribution.manifest.list.v2+json
Accept: application/vnd.oci.image.manifest.v1+json
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 5
retry-interval: 2000
HTTP 200
[Captures]
liste: header "Docker-Content-Digest"
plateforme: jsonpath "$.manifests[?(@.platform.architecture == 'amd64')].digest" nth 0
[Asserts]
header "Docker-Content-Digest" startsWith "sha256:"
header "Content-Type" matches "(index|list)"
jsonpath "$.manifests" count > 1

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/manifests/{{plateforme}}
Accept: application/vnd.oci.image.manifest.v1+json
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Captures]
configuration: jsonpath "$.config.digest"
couche: jsonpath "$.layers[0].digest"
[Asserts]
header "Docker-Content-Digest" == "{{plateforme}}"
jsonpath "$.layers" count >= 1

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/blobs/{{configuration}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "{{configuration}}"
jsonpath "$.architecture" == "amd64"
jsonpath "$.os" == "linux"

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/blobs/{{couche}}
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "{{couche}}"
bytes startsWith hex,1f8b;

# Deuxième lecture par la liste : servie du cache, même empreinte.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/manifests/latest
Accept: application/vnd.oci.image.index.v1+json
Accept: application/vnd.docker.distribution.manifest.list.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Docker-Content-Digest" == "{{liste}}"

# Image inconnue de Docker Hub : MANIFEST_UNKNOWN (ou NAME_UNKNOWN), pas de faux succès.
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/manifests/etiquette-inexistante-preuve
Accept: application/vnd.docker.distribution.manifest.v2+json
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
jsonpath "$.errors[0].code" matches "^(MANIFEST_UNKNOWN|NAME_UNKNOWN)$"

# Sans identifiants : 401 (R76).
GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/manifests/latest
HTTP 401
[Asserts]
jsonpath "$.errors[0].code" == "UNAUTHORIZED"

# Envoi refusé : un proxy est en lecture seule.
POST http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/library/hello-world/blobs/uploads/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP *
[Asserts]
status >= 400
status < 500

# D-023 : l'image tirée est un composant de CONTENU.
GET {{base}}/api/v1/search/components?repository={{n}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "library/hello-world"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
