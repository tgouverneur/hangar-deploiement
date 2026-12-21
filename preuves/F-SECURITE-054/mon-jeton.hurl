# F-SECURITE-054 : mon jeton (RG-SECURITE-117) : aucun jeton au départ ; après confirmation du mot de passe (ticket à usage
# unique, RG-SECURITE-018), créé à la première demande (201), relu ensuite (200, mêmes codes), renouvelé (201, autres codes) ;
# ticket déjà servi : refus 403. L'ancien jeton ne s'authentifie plus, le nouveau oui.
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
  "userId": "j54-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Jeton",
  "email": "jeton@example.org",
  "status": "active",
  "password": "preuve-jeton-54",
  "roles": ["{{role}}"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/session
[Options]
delay: 5500
{
  "username": "{{uid}}",
  "password": "preuve-jeton-54"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

GET {{base}}/api/v1/security/account/token
HTTP 200
[Asserts]
jsonpath "$.exists" == false
jsonpath "$.expired" == false

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{uid}}", "password": "preuve-jeton-54" }
HTTP 201
[Captures]
t1: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{t1}}" }
HTTP 201
[Captures]
nom1: jsonpath "$.nameCode"
passe1: jsonpath "$.passCode"
[Asserts]
jsonpath "$.expiresAt" isString

# Le même ticket ne sert qu'une fois.
POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{t1}}" }
HTTP 403
[Asserts]
jsonpath "$.status" == 403

GET {{base}}/api/v1/security/account/token
HTTP 200
[Asserts]
jsonpath "$.exists" == true
jsonpath "$.createdAt" isString

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{uid}}", "password": "preuve-jeton-54" }
HTTP 201
[Captures]
t2: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reveal
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{t2}}" }
HTTP 200
[Asserts]
jsonpath "$.nameCode" == "{{nom1}}"
jsonpath "$.passCode" == "{{passe1}}"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{ "username": "{{uid}}", "password": "preuve-jeton-54" }
HTTP 201
[Captures]
t3: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

POST {{base}}/api/v1/security/account/token/reset
X-XSRF-TOKEN: {{xsrf}}
{ "ticket": "{{t3}}" }
HTTP 201
[Captures]
nom2: jsonpath "$.nameCode"
passe2: jsonpath "$.passCode"
[Asserts]
jsonpath "$.passCode" != "{{passe1}}"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom1}}: {{passe1}}
HTTP 401
[Asserts]
status == 401

GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom2}}: {{passe2}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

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

# Utilisateur supprimé : son jeton disparaît avec lui (Q-SECURITE-005).
GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom2}}: {{passe2}}
HTTP 401
[Asserts]
status == 401

DELETE {{base}}/api/v1/security/roles/{{role}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
