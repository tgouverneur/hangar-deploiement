# F-COQUILLE-006 : session sans état local (Hangar remplace le jeton JWT par une session en base, X-002) : cookie
# HttpOnly, reconnu par chaque instance, refusé après déconnexion.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
s: cookie "HANGAR_SESSION"
xsrf: cookie "XSRF-TOKEN"
[Asserts]
cookie "HANGAR_SESSION[HttpOnly]" exists
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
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
Cookie: HANGAR_SESSION={{s}}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"
