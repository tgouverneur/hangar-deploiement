# F-ADMIN-017 : modifier les notes d'une capacité.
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
jsonpath "$.notes" == null

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "notes": "Adresse vue des clients", "properties": { "url": "https://hangar.example.org" } }
HTTP 200
[Asserts]
jsonpath "$.notes" == "Adresse vue des clients"

GET {{base}}/api/v1/capabilities
HTTP 200
[Asserts]
jsonpath "$.items[?(@.id=='{{id}}')].notes" includes "Adresse vue des clients"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
