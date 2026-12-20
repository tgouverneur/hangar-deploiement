# F-SECURITE-080 : la méthode HTTP donne l'action : bob (*:read) lit, mais ne crée, ne modifie ni ne supprime.
POST {{base}}/api/v1/session
{
  "username": "bob",
  "password": "demo-bob-2026"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.userId" == "bob"

GET {{base}}/api/v1/security/privileges/demo-deploy
HTTP 200
[Asserts]
jsonpath "$.name" == "demo-deploy"

DELETE {{base}}/api/v1/security/privileges/demo-deploy
X-XSRF-TOKEN: {{xsrf}}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"

GET {{base}}/api/v1/security/privileges/demo-deploy
X-HTTP-Method-Override: DELETE
HTTP 200
[Asserts]
jsonpath "$.name" == "demo-deploy"
