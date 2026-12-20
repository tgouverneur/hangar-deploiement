# F-SECURITE-006 : rôles locaux d'un utilisateur externe. Tant qu'aucun annuaire n'est servi, une source autre que
# local est inconnue (404 propre au module), jamais un faux succès.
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

PUT {{base}}/api/v1/security/users/ldap/quelquun/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "roles": ["demo-dev"]
}
HTTP 404
[Asserts]
jsonpath "$.status" == 404
