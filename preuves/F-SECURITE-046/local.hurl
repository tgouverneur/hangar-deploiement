# F-SECURITE-046 : royaume d'authentification locale : bon mot de passe accepté, mauvais refusé, compte désactivé refusé
# (carol, désactivée par la démonstration).
GET {{base}}/api/v1/session
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == false

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "mauvais-{{newUuid}}"
}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.bad-credentials"

POST {{base}}/api/v1/session
{
  "username": "carol",
  "password": "demo-carol-2026"
}
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.bad-credentials"

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"
