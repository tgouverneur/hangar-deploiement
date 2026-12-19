# F-COQUILLE-004 : se connecter (POST /api/v1/session, commun.yaml). Refus sans session, puis session ouverte et partagée.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "wrong-{{newUuid}}"
}
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"
jsonpath "$.code" == "auth.bad-credentials"
cookie "HANGAR_SESSION" not exists

POST {{base}}/api/v1/session
{
  "username": "",
  "password": ""
}
HTTP 400
[Asserts]
jsonpath "$.code" == "request.invalid"
jsonpath "$.errors[*].field" contains "username"
jsonpath "$.errors[*].field" contains "password"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
cookie "HANGAR_SESSION[HttpOnly]" exists
jsonpath "$.authenticated" == true
jsonpath "$.userId" == "{{utilisateur}}"

# La session tient sur les deux instances (répartiteur sans affinité, X-002) : quatre lectures de suite.
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
