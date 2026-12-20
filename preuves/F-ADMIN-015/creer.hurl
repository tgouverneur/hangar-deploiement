# F-ADMIN-015 : créer une capacité (type « Public address ») : adresse invalide refusée sous son champ ; créée, active ;
# une seconde du même type unique est refusée (409). Supprimée à la fin.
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
{ "typeId": "baseurl", "properties": { "url": "pas une adresse" } }
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" contains "url"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "notes": "preuve", "properties": { "url": "https://hangar.example.org" } }
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.typeId" == "baseurl"
jsonpath "$.enabled" == true
jsonpath "$.state" == "active"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{ "typeId": "baseurl", "properties": { "url": "https://autre.example.org" } }
HTTP 409
[Asserts]
header "Content-Type" contains "application/problem+json"

GET {{base}}/api/v1/capabilities
HTTP 200
[Asserts]
jsonpath "$.items[?(@.typeId=='baseurl')].id" includes "{{id}}"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
