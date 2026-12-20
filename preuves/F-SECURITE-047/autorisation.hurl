# F-SECURITE-047 : royaume d'autorisation locale : les privilèges d'un utilisateur sont ceux de ses rôles, rôles contenus
# compris (alice : demo-dev contient hangar-anonymous).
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

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.privileges" includes "deploy:read"
jsonpath "$.privileges" includes "search:read"
jsonpath "$.privileges" not includes "*"
