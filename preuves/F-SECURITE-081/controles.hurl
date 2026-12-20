# F-SECURITE-081 : contrôle des droits sur chaque opération, appel direct du serveur compris.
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

GET {{base}}/api/v1/ui/usage
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

POST {{base}}/api/v1/security/session-secret/reset
X-XSRF-TOKEN: {{xsrf}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/security/users/local/..%2F..%2Fui%2Fusage
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
