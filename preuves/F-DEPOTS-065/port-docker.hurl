# F-DEPOTS-065 (RG-DEPOTS-051, Q-FORMATS-008) : un dépôt docker reçoit un port dédié, et l'adresse montrée est celle que les
# clients joignent, même quand le répartiteur publie la plage sur d'autres ports (pile décalée, démonstration D-021) : un
# utilisateur qui n'existe que dans cette pile est reconnu sur /v2/ à cette adresse ; sans identifiants, /v2/ défie (401).
# Vérification rattrapage A, DEPOTS (2026-12-20) : l'adresse montrait le port interne (18000…), celui d'une autre pile.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{"userId": "preuve-dk-{{newUuid}}", "firstName": "Preuve", "lastName": "Docker", "email": "preuve-docker@example.org", "status": "active", "password": "mot-de-passe-de-preuve", "roles": ["hangar-anonymous"]}
HTTP 201
[Captures]
u: jsonpath "$.userId"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-dk-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": true}, "hosted": {"uploadPolicy": "ALLOW", "latestTagAlwaysReplaceable": false}}
HTTP 201
[Captures]
n: jsonpath "$.name"
adresse: jsonpath "$.docker.address"
[Asserts]
jsonpath "$.docker.port" >= 18000
jsonpath "$.docker.port" <= 18099
jsonpath "$.docker.address" startsWith "http"

GET {{adresse}}v2/
HTTP 401
[Asserts]
header "WWW-Authenticate" exists
header "Docker-Distribution-API-Version" == "registry/2.0"

GET {{adresse}}v2/
[BasicAuth]
{{u}}: mot-de-passe-de-preuve
HTTP 200
[Asserts]
header "Docker-Distribution-API-Version" == "registry/2.0"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/security/users/local/{{u}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
