# F-ADMIN-019 : supprimer une capacité : elle disparaît (404) ; la capacité système « Task scheduler » est refusée.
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

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/capabilities/{{id}}
HTTP 404
[Asserts]
header "Content-Type" contains "application/problem+json"

GET {{base}}/api/v1/capabilities
HTTP 200
[Captures]
systeme: jsonpath "$.items[?(@.typeId=='scheduling.scheduler')].id" nth 0
[Asserts]
jsonpath "$.items[?(@.typeId=='scheduling.scheduler')].system" includes true

DELETE {{base}}/api/v1/capabilities/{{systeme}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"
