# F-COQUILLE-052 : centre d'usage : administrateur seulement ; trois chiffres.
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

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true

GET {{base}}/api/v1/ui/usage
HTTP 200
[Asserts]
jsonpath "$.componentsStored" isInteger
