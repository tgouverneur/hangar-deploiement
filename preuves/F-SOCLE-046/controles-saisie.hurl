# F-SOCLE-046 : contrôles de saisie communs : messages par champ, code value.*, dans le document de problème.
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
  "userId": "p-socle-{{newUuid}}",
  "firstName": "",
  "lastName": "Preuve",
  "email": "pas-un-courriel",
  "status": "active",
  "password": "preuve-2026-mot",
  "roles": ["demo-dev"]
}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[*].code" includes "value.required"
jsonpath "$.errors[*].code" includes "value.email.invalid"
