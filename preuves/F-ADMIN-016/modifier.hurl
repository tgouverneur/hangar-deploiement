# F-ADMIN-016 : modifier les paramètres d'une capacité : l'adresse changée est relue. F-ADMIN-017 et -018 dans leurs dossiers.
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
POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "https://hangar.example.org" } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.state" == "active"

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "properties": { "url": "https://depots.example.org/hangar" } }
HTTP 200
[Asserts]
jsonpath "$.properties.url" == "https://depots.example.org/hangar"

GET {{base}}/api/v1/capabilities/{{id}}
HTTP 200
[Asserts]
jsonpath "$.properties.url" == "https://depots.example.org/hangar"
jsonpath "$.summary" contains "depots.example.org"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
