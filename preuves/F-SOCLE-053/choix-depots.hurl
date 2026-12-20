# F-SOCLE-053 : liste de choix des dépôts : entrées « Every … » (tous, puis par format) même sans dépôt.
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

GET {{base}}/api/v1/choices/repositories?entries=all-and-formats
HTTP 200
[Asserts]
jsonpath "$[0].id" == "*"
jsonpath "$[0].name" == "Every repository"
jsonpath "$[*].id" includes "*-maven2"
