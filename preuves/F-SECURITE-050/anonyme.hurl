# F-SECURITE-050 : écran Anonymous Access : lu et enregistré (settings:read / settings:update) ; utilisateur obligatoire.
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

GET {{base}}/api/v1/security/anonymous
HTTP 200
[Asserts]
jsonpath "$.userId" == "anonymous"
jsonpath "$.realm" == "local-authenticating"

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true,
  "userId": "",
  "realm": "local-authenticating"
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].field" includes "userId"

PUT {{base}}/api/v1/security/anonymous
X-XSRF-TOKEN: {{xsrf}}
{
  "enabled": true,
  "userId": "anonymous",
  "realm": "local-authenticating"
}
HTTP 200
[Asserts]
jsonpath "$.enabled" == true
