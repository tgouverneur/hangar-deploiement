# F-COQUILLE-007 : confirmer son mot de passe : ticket rendu ; autre nom ou mauvais mot de passe refusés (la session
# reste ouverte) ; sans session : 401.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == false

POST {{base}}/api/v1/ui/password-confirmations
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "bob",
  "password": "{{mot_de_passe}}"
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "coquille.confirmation.username.mismatch"

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "faux-{{newUuid}}"
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "coquille.confirmation.password.refused"

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/ui/password-confirmations
X-XSRF-TOKEN: {{xsrf}}
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 201
[Asserts]
jsonpath "$.ticket" isString
