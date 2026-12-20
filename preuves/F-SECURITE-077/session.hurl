# F-SECURITE-077 : session des écrans : cookie HttpOnly, reconnue par chaque requête, fermée par la déconnexion.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
cookie "HANGAR_SESSION[HttpOnly]" exists
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/account
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"
