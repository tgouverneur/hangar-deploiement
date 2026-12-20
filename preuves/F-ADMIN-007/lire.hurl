# F-ADMIN-007 : API, lire la configuration du courriel ; le mot de passe n'est jamais rendu.
GET {{base}}/api/v1/email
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
GET {{base}}/api/v1/email
HTTP 200
[Asserts]
jsonpath "$.password" == null
jsonpath "$.host" exists
jsonpath "$.port" >= 1
jsonpath "$.fromAddress" exists
