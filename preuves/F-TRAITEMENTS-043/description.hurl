# F-TRAITEMENTS-043 : description de l'API (OpenAPI 3.1) en JSON et en YAML ; réservée aux connectés.
GET {{base}}/api/v1/openapi.json
HTTP 401
[Asserts]
header "Content-Type" contains "application/problem+json"

POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/openapi.json
HTTP 200
[Asserts]
jsonpath "$.openapi" == "3.1.0"
jsonpath "$.info.title" == "Hangar API"
jsonpath "$.paths['/tasks'].get" exists
jsonpath "$.paths['/storages'].get" exists
jsonpath "$.paths['/capabilities'].get" exists
body not contains "Nexus"

GET {{base}}/api/v1/openapi.yaml
HTTP 200
[Asserts]
header "Content-Type" contains "yaml"
body contains "openapi: 3.1.0"
