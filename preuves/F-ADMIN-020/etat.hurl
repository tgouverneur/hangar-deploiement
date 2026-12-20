# F-ADMIN-020 : état et notice d'une capacité : « About » du type, état « active », et l'explication quand elle est coupée.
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
jsonpath "$.items[?(@.id=='baseurl')].about" count == 1

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "https://etat.example.org" } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.state" == "active"

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": false, "properties": { "url": "https://etat.example.org" } }
HTTP 200
[Asserts]
jsonpath "$.state" != "active"
jsonpath "$.stateExplanation" exists

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
