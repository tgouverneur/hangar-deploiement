# F-SECURITE-001 : écran Security. Ce qu'il lit : la session et ses privilèges (les entrées visibles en découlent,
# RG-SECURITE-001) ; un utilisateur sans privilège de sécurité n'y a rien, un administrateur a tout.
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

GET {{base}}/api/v1/session
HTTP 200
[Asserts]
jsonpath "$.administrator" == true
jsonpath "$.privileges" includes "*"
