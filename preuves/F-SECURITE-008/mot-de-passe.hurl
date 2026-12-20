# F-SECURITE-008 : changer le mot de passe d'un autre utilisateur, avec un ticket de reconfirmation (RG-SECURITE-018) ;
# sans ticket : refus ; ticket à usage unique ; le nouveau mot de passe ouvre une session.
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

POST {{base}}/api/v1/security/local-users
X-XSRF-TOKEN: {{xsrf}}
{
  "userId": "p8-{{newUuid}}",
  "firstName": "Essai",
  "lastName": "Preuve",
  "email": "essai@example.org",
  "status": "active",
  "password": "preuve-2026-mot",
  "roles": ["demo-dev"]
}
HTTP 201
[Captures]
uid: jsonpath "$.userId"

PUT {{base}}/api/v1/security/local-users/{{uid}}/password
X-XSRF-TOKEN: {{xsrf}}
{
  "password": "nouveau-2026-mot"
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "ticket"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 201
[Captures]
ticket: jsonpath "$.ticket"
[Asserts]
jsonpath "$.ticket" isString

PUT {{base}}/api/v1/security/local-users/{{uid}}/password
X-XSRF-TOKEN: {{xsrf}}
{
  "password": "nouveau-2026-mot",
  "ticket": "{{ticket}}"
}
HTTP 204
[Asserts]
bytes count == 0

PUT {{base}}/api/v1/security/local-users/{{uid}}/password
X-XSRF-TOKEN: {{xsrf}}
{
  "password": "encore-2026-mot",
  "ticket": "{{ticket}}"
}
HTTP 403
[Asserts]
jsonpath "$.code" == "securite.confirmation.expired"

GET {{base}}/api/v1/session
[BasicAuth]
{{uid}}: nouveau-2026-mot
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{uid}}"

DELETE {{base}}/api/v1/security/users/local/{{uid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
