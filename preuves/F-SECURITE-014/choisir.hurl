# F-SECURITE-014 : fenêtres de choix des privilèges et rôles d'un rôle : listes complètes, filtrables par nom.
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

GET {{base}}/api/v1/security/privileges?size=100
HTTP 200
[Asserts]
jsonpath "$.items[*].name" includes "demo-deploy"
jsonpath "$.items[*].name" includes "demo-all-read"

GET {{base}}/api/v1/security/roles
HTTP 200
[Asserts]
jsonpath "$.items[*].id" includes "demo-dev"
jsonpath "$.items[*].id" includes "hangar-anonymous"
