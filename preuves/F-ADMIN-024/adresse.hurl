# F-ADMIN-024 : capacité « Public address » : adresse enregistrée, résumée dans la liste ; adresse sans schéma refusée.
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
GET {{base}}/api/v1/capability-types
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id=='baseurl')].name" includes "Public address"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "hangar.example.org" } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" contains "url"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "https://hangar.example.org:8443/" } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.summary" contains "https://hangar.example.org:8443"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
