# F-SECURITE-067 : se connecter : champs vides refusés, mauvais mot de passe refusé (401, sans session), puis connexion.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == false

POST {{base}}/api/v1/session
{
  "username": "",
  "password": ""
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].field" includes "username"
jsonpath "$.errors[*].field" includes "password"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "faux-{{newUuid}}"
}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.bad-credentials"
cookie "HANGAR_SESSION" not exists

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
