# F-STOCKAGE-041 : listes de choix des stockages (tableau nu) : « all » avec les groupes, « non-group-with-any » sans.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/choices/storages?variant=all
HTTP 200
[Asserts]
jsonpath "$[*].id" includes "default"
jsonpath "$[*].id" includes "demo-group"

GET {{base}}/api/v1/choices/storages?variant=non-group-with-any
HTTP 200
[Asserts]
jsonpath "$[*].id" not includes "demo-group"

GET {{base}}/api/v1/choices/storages
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "variant"
