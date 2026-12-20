# F-SECURITE-021 : type Application : domaine + actions ; liste des actions proposées ; permission calculée.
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

GET {{base}}/api/v1/security/privilege-types/application/actions
HTTP 200
[Asserts]
jsonpath "$[*].id" includes "read"
jsonpath "$[*].id" includes "*"

GET {{base}}/api/v1/security/privilege-types
HTTP 200
[Asserts]
jsonpath "$.items[*].id" includes "application"
jsonpath "$.items[*].id" includes "wildcard"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "a-{{newUuid}}",
  "type": "application",
  "properties": {"domain": "preuve", "actions": ["read", "update"]}
}
HTTP 201
[Captures]
pn: jsonpath "$.name"
[Asserts]
jsonpath "$.permission" == "preuve:read,update"

DELETE {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
