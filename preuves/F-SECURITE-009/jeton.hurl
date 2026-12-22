# F-SECURITE-009 : un administrateur réinitialise le jeton d'un utilisateur (RG-SECURITE-022, Q-SECURITE-005) : le jeton
# existant ne s'authentifie plus ; un nouveau couple est créé à la demande suivante. Utilisateur inconnu : 404.
# Préparation : jetons utilisateur actifs et royaume user-token en usage (état de la démonstration), vus en 5 s (D-009).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"] }
HTTP 200
[Asserts]
jsonpath "$.active" includes "user-token"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{"id": "preuve-jeton-{{newUuid}}", "name": "Preuve jeton {{newUuid}}", "description": "Preuve", "source": "local", "privileges": ["hangar-usertoken-current-read"], "roles": ["demo-dev"]}
HTTP 201
[Captures]
role: jsonpath "$.id"

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "j9-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Jeton",
  "email": "jeton@example.org",
  "status": "active",
  "password": "preuve-jeton-9",
  "roles": ["{{role}}"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# L'utilisateur se connecte, confirme son mot de passe et obtient son jeton (créé à la première demande).
POST {{base}}/api/v1/session
[Options]
delay: 5500
{
  "username": "{{uid}}",
  "password": "preuve-jeton-9"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{uid}}", "password": "preuve-jeton-9" }
HTTP 201
[Captures]
ticket: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{ticket}}" }
HTTP 201
[Captures]
nom: jsonpath "$.nameCode"
passe: jsonpath "$.passCode"
[Asserts]
jsonpath "$.nameCode" matches /^[^ ]{8}$/
jsonpath "$.passCode" matches /^[^ ]{44}$/

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Le jeton s'authentifie (Basic) au nom de l'utilisateur.
GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

# L'administrateur réinitialise ce jeton.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/security/users/local/{{uid}}/token
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/users/local/inconnu-{{newUuid}}/token
X-XSRF-TOKEN: {{xsrf}}
HTTP 404
[Asserts]
jsonpath "$.status" == 404

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Le jeton réinitialisé est refusé, sur chaque instance (deux appels : tourniquet du répartiteur).
GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom}}: {{passe}}
HTTP 401
[Asserts]
status == 401

GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom}}: {{passe}}
HTTP 401
[Asserts]
status == 401

# Nettoyage.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
