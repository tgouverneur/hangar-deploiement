# F-SECURITE-002 : écran Users. Liste des utilisateurs locaux (users:read), recherche par début d'identifiant sans casse,
# refus sans droit (alice, rôle demo-dev de la démonstration).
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

GET {{base}}/api/v1/security/users?source=local
HTTP 200
[Asserts]
jsonpath "$.items[*].userId" includes "admin"
jsonpath "$.items[*].userId" includes "anonymous"
jsonpath "$.items[0].source" == "local"

GET {{base}}/api/v1/security/users?source=local&q=ADM
HTTP 200
[Asserts]
jsonpath "$.items[*].userId" includes "admin"
jsonpath "$.items[*].userId" not includes "anonymous"

POST {{base}}/api/v1/session
{
  "username": "alice",
  "password": "demo-alice-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "alice"

GET {{base}}/api/v1/security/users?source=local
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
