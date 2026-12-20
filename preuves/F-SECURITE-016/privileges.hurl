# F-SECURITE-016 : écran Privileges : liste paginée (privileges:read), intégrés et créés ; refus sans droit.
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

GET {{base}}/api/v1/security/privileges?size=100
HTTP 200
[Asserts]
jsonpath "$.items[?(@.builtIn==true)]" count > 10
jsonpath "$.items[*].name" includes "demo-deploy"
jsonpath "$.page.totalElements" > 10

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

GET {{base}}/api/v1/security/privileges
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
