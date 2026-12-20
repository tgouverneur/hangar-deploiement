# F-STOCKAGE-036 : API, lire un stockage File ; inconnu : 404.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/storages/default
HTTP 200
[Asserts]
jsonpath "$.kind" == "file"
jsonpath "$.file.path" exists

GET {{base}}/api/v1/storages/inconnu-{{newUuid}}
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"
