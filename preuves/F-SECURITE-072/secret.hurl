# F-SECURITE-072 : réinitialiser le secret des sessions (permission totale) : toutes les sessions sont fermées.
POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.userId" == "alice"

POST {{base}}/api/v1/security/session-secret/reset
X-XSRF-TOKEN: {{xsrf}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/security/session-secret/reset
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.authenticated" == false
