# F-SECURITE-010 : écran Roles : liste (roles:read et privileges:read), rôles intégrés marqués ; refus sans droit.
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

GET {{base}}/api/v1/security/roles
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id=='hangar-admin')].builtIn" includes true
jsonpath "$.items[?(@.id=='demo-ops')].roles[0]" nth 0 == "demo-dev"

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

GET {{base}}/api/v1/security/roles
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
