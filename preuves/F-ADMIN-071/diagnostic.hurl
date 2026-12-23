# F-ADMIN-071 : diagnostic de sécurité d'un utilisateur (rôles et privilèges effectifs) ; inconnu : 404.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/security-diagnostic/users/{{utilisateur}}
HTTP 200
[Asserts]
jsonpath "$.userId" == "{{utilisateur}}"
jsonpath "$.roles[*].id" includes "hangar-admin"
body not contains "password"

GET {{base}}/api/v1/security-diagnostic/users/personne-inconnue
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"
