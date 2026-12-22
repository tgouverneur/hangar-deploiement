# F-SECURITE-053 : réinitialiser tous les jetons (RG-SECURITE-116) : le jeton existant d'un utilisateur ne s'authentifie plus ;
# jetons coupés : 409. Le texte à taper est demandé par l'écran (preuve d'écran).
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

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{utilisateur}}", "password": "{{mot_de_passe}}" }
HTTP 201
[Captures]
ticket: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{ticket}}" }
HTTP *
[Captures]
nom: jsonpath "$.nameCode"
passe: jsonpath "$.passCode"
[Asserts]
status >= 200
status <= 201

GET {{base}}/api/v1/security/account
[Options]
delay: 5500
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"

DELETE {{base}}/api/v1/security/user-tokens
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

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

GET {{base}}/api/v1/security/account/token
HTTP 200
[Asserts]
jsonpath "$.exists" == false

# Jetons coupés : réinitialisation refusée (409), puis remis à l'état de la démonstration.
PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": false, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.enabled" == false

DELETE {{base}}/api/v1/security/user-tokens
X-XSRF-TOKEN: {{xsrf}}
[Options]
delay: 5500
HTTP 409
[Asserts]
jsonpath "$.status" == 409

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": false, "expirationDays": 30 }
HTTP 200
[Asserts]
jsonpath "$.enabled" == true

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.expirationDays" == 90
