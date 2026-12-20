# F-ADMIN-018 : désactiver puis réactiver une capacité : état « disabled » puis « active ».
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

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": false, "properties": { "url": "https://hangar.example.org" } }
HTTP 200
[Asserts]
jsonpath "$.enabled" == false
jsonpath "$.state" != "active"

PUT {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
{ "enabled": true, "properties": { "url": "https://hangar.example.org" } }
HTTP 200
[Asserts]
jsonpath "$.enabled" == true
jsonpath "$.state" == "active"

DELETE {{base}}/api/v1/capabilities/{{id}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
