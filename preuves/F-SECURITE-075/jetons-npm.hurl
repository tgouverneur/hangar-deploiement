# F-SECURITE-075, F-SECURITE-076 (RG-SECURITE-078, RG-SECURITE-079) : la clé rendue par « npm login » est du domaine npm.
# Elle authentifie sur un dépôt npm tant que le royaume « npm tokens » (npm-token) est en usage ; jamais sur l'API ;
# royaume retiré : refusée (401), Basic toujours accepté ; royaume remis : acceptée de nouveau.
# Jeton anti-CSRF : le cookie XSRF-TOKEN n'est posé qu'une fois par visiteur (pas à chaque connexion) : lu au début.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

PUT {{base}}/repository/npm-hosted-ex/-/user/org.couchdb.user:{{utilisateur}}
{"_id": "org.couchdb.user:{{utilisateur}}", "name": "{{utilisateur}}", "password": "{{mot_de_passe}}", "type": "user", "roles": []}
HTTP 201
[Captures]
cle: jsonpath "$.token"

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
HTTP 200
[Asserts]
jsonpath "$.username" == "{{utilisateur}}"

GET {{base}}/api/v1/session
Authorization: Bearer {{cle}}
HTTP 401

POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200

GET {{base}}/api/v1/security/realms
HTTP 200
[Asserts]
jsonpath "$.available[?(@.id=='npm-token')].name" nth 0 == "npm tokens"
jsonpath "$.active" includes "npm-token"

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "default-role"] }
HTTP 200

# Vu par toutes les instances en 5 s au plus (X-002, D-009).
GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
[Options]
retry: 20
retry-interval: 500
HTTP 401

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
[Options]
delay: 5000
HTTP 401

GET {{base}}/repository/npm-hosted-ex/-/whoami
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"] }
HTTP 200

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
[Options]
retry: 20
retry-interval: 500
HTTP 200

GET {{base}}/repository/npm-hosted-ex/-/whoami
Authorization: Bearer {{cle}}
[Options]
delay: 5000
HTTP 200

DELETE {{base}}/repository/npm-hosted-ex/-/user/token/{{cle}}
Authorization: Bearer {{cle}}
HTTP 200
