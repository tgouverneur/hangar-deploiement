# F-SECURITE-055 : authentification par jeton utilisateur (royaume user-token, RG-SECURITE-118, Q-SECURITE-005) : le couple
# nom / passe s'utilise en Basic, sur l'API et sur un dépôt (comme mvn, curl) ; un passe faux est refusé. « Repositories accept
# user tokens only » : le vrai mot de passe est refusé sur /repository/ et sur le /v2/ d'un dépôt docker (son port), le jeton y est accepté, la connexion aux écrans
# reste permise avec le vrai mot de passe. Réglages remis à l'état de la démonstration à la fin.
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
jsonpath "$.protectRepositories" == false

PUT {{base}}/api/v1/security/realms
X-XSRF-TOKEN: {{xsrf}}
{ "active": ["local-authenticating", "ldap", "user-token", "npm-token", "default-role"] }
HTTP 200
[Asserts]
jsonpath "$.active" includes "user-token"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-jeton-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
r: jsonpath "$.name"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-jeton-{{newUuid}}", "format": "docker", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "docker": {}}
HTTP 201
[Captures]
d: jsonpath "$.name"
p: jsonpath "$.docker.port" toString regex "^180(\\d\\d)$"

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
jsonpath "$.passCode" matches /^[^ ]{44}$/

# Jeton en Basic : API et dépôt (après 5 s : réglages et royaumes vus par les deux instances, D-009).
GET {{base}}/api/v1/security/account
[Options]
delay: 5500
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"

PUT {{base}}/repository/{{r}}/jeton/a.txt
[BasicAuth]
{{nom}}: {{passe}}
```
envoi par jeton
```
HTTP 201
[Asserts]
status == 201

GET {{base}}/repository/{{r}}/jeton/a.txt
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
body contains "envoi par jeton"

GET {{base}}/api/v1/security/account
[BasicAuth]
{{nom}}: passe-faux-passe-faux-passe-faux-passe-faux-x
HTTP 401
[Asserts]
status == 401

# Les dépôts n'acceptent plus que les jetons.
PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": true, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.protectRepositories" == true

PUT {{base}}/repository/{{r}}/jeton/b.txt
[Options]
delay: 5500
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
envoi par mot de passe
```
HTTP 401
[Asserts]
status == 401

PUT {{base}}/repository/{{r}}/jeton/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
envoi par mot de passe
```
HTTP 401
[Asserts]
status == 401

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 401
[Asserts]
status == 401

GET http://127.0.0.1:{{docker_prefixe}}{{p}}/v2/
[BasicAuth]
{{nom}}: {{passe}}
HTTP 200
[Asserts]
body == "{}"

PUT {{base}}/repository/{{r}}/jeton/c.txt
[BasicAuth]
{{nom}}: {{passe}}
```
envoi par jeton, dépôts protégés
```
HTTP 201
[Asserts]
status == 201

# Les écrans acceptent toujours le vrai mot de passe.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

PUT {{base}}/api/v1/security/user-tokens/settings
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "protectRepositories": false, "expirationEnabled": true, "expirationDays": 90 }
HTTP 200
[Asserts]
jsonpath "$.protectRepositories" == false

DELETE {{base}}/api/v1/repositories/{{r}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{d}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
