# F-COQUILLE-014 : contrôle d'accès : une page réservée appelée sans session est refusée par le serveur (401), avec un
# droit manquant aussi (403) ; les écrans en déduisent la page de connexion ou de refus.
GET {{base}}/api/v1/security/users?source=local
HTTP 401
[Asserts]
jsonpath "$.code" == "auth.required"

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
