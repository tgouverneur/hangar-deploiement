# F-STOCKAGE-045 : la base de données (PostgreSQL seul, X-004) : adresse, utilisateur, pool ; aucun mot de passe rendu.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/database
HTTP 200
[Asserts]
jsonpath "$.postgresql" == true
jsonpath "$.connectionAddress" startsWith "jdbc:postgresql://"
jsonpath "$.maximumConnections" >= 1
body not contains "password"
body not contains "h2"
