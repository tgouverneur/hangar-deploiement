# F-SECURITE-015 : chercher les rôles d'une source externe. Sans annuaire servi : source inconnue (404), aucun faux résultat.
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

GET {{base}}/api/v1/security/user-sources/ldap/roles?query=dev
HTTP 404
[Asserts]
jsonpath "$.code" == "securite.source.not-found"
