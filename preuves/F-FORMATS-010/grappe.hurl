# F-FORMATS-010 (RG-FORMATS-030 origine ; RG-FORMATS-031 et E-FORMATS-002 Hangar) : en grappe, aucun format n'est refusé
# (« not supported in clustered mode ») : un dépôt hosted de chacun des sept formats (maven2, raw, apt, npm, pypi, helm,
# docker ; apt en proxy vers le dépôt raw de la pile, un hosted apt exigeant une clé privée) répond par son protocole
# sur la pile à deux serveurs, deux fois de suite (répartiteur sans affinité : les deux
# instances), jamais en 400.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "maven2", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}}
HTTP 201
[Captures]
mv: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
rw: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "apt", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "stable", "flat": false}, "proxy": {"remoteUrl": "http://repartiteur:8080/repository/{{rw}}/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": false, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": false}}
HTTP 201
[Captures]
ap: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "npm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
np: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "pypi", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
py: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "helm", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}}
HTTP 201
[Captures]
hm: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-ha-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "docker": {}}
HTTP 201
[Captures]
dk: jsonpath "$.name"
dp: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

PUT {{base}}/repository/{{mv}}/com/example/preuve-ha/1.0/preuve-ha-1.0.pom
Content-Type: application/xml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
```
<project><modelVersion>4.0.0</modelVersion><groupId>com.example</groupId><artifactId>preuve-ha</artifactId><version>1.0</version></project>
```
HTTP 201

GET {{base}}/repository/{{mv}}/com/example/preuve-ha/1.0/preuve-ha-1.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve-ha"

GET {{base}}/repository/{{mv}}/com/example/preuve-ha/1.0/preuve-ha-1.0.pom
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve-ha"

PUT {{base}}/repository/{{rw}}/ha/preuve.txt
Content-Type: text/plain
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
preuve grappe
```
HTTP 201

GET {{base}}/repository/{{rw}}/ha/preuve.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve grappe"

GET {{base}}/repository/{{rw}}/ha/preuve.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "preuve grappe"

GET {{base}}/repository/{{ap}}/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
body not contains "clustered"

GET {{base}}/repository/{{ap}}/dists/stable/Release
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 404
[Asserts]
body not contains "clustered"

GET {{base}}/repository/{{np}}/-/v1/search?text=preuve-ha
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.objects" count == 0

GET {{base}}/repository/{{np}}/-/v1/search?text=preuve-ha
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
jsonpath "$.objects" count == 0

GET {{base}}/repository/{{py}}/simple/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body not contains "clustered"

GET {{base}}/repository/{{py}}/simple/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body not contains "clustered"

GET {{base}}/repository/{{hm}}/index.yaml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "apiVersion"

GET {{base}}/repository/{{hm}}/index.yaml
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body contains "apiVersion"

GET http://127.0.0.1:{{docker_prefixe}}{{dp}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 30
retry-interval: 200
HTTP 200
[Asserts]
header "Docker-Distribution-API-Version" == "registry/2.0"

GET http://127.0.0.1:{{docker_prefixe}}{{dp}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
header "Docker-Distribution-API-Version" == "registry/2.0"

DELETE {{base}}/api/v1/repositories/{{mv}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{rw}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{ap}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{np}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{py}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{hm}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{dk}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
