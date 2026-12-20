# F-SECURITE-074 : authentification HTTP Basic sur l'API : sans session ni jeton anti-CSRF ; mauvais mot de passe 401.
GET {{base}}/api/v1/session
[BasicAuth]
alice: demo-alice-2026
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"
cookie "HANGAR_SESSION" not exists

GET {{base}}/api/v1/security/users?source=local
[BasicAuth]
alice: faux
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

GET {{base}}/api/v1/security/users?source=local
[BasicAuth]
bob: demo-bob-2026
HTTP 200
[Asserts]
jsonpath "$.items" count > 0
