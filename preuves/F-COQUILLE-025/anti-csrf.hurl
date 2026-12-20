# F-COQUILLE-025 : jeton anti-CSRF des écrans : cookie XSRF-TOKEN lisible, à renvoyer en X-XSRF-TOKEN.
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
cookie "XSRF-TOKEN" exists
cookie "XSRF-TOKEN[HttpOnly]" not exists

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

DELETE {{base}}/api/v1/session
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.csrf"

DELETE {{base}}/api/v1/session
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
