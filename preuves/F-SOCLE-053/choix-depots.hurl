# F-SOCLE-053 : liste de choix des dépôts : les dépôts par nom, puis les entrées « Every … » (tous, puis par format, apt à raw), en fin de liste (RG-SOCLE-112).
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
jsonpath "$[*].id" includes "*"
jsonpath "$[?(@.id == '*')].name" includes "Every repository"
jsonpath "$[*].id" includes "*-raw"
jsonpath "$[*].id" includes "demo-docs"
jsonpath "$[*].id" includes "*-maven2"
