# F-SECURITE-003 : sources d'utilisateurs (filtre de l'écran Users) : Local seulement tant qu'aucun annuaire n'est servi.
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

GET {{base}}/api/v1/security/user-sources
HTTP 200
[Asserts]
jsonpath "$.items[0].id" == "local"
jsonpath "$.externalRoleQueryMinLength" == 3
