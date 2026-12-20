# F-SECURITE-018 : créer un privilège ; nom contrôlé ; au moins une action ; nom unique.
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

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "_mauvais",
  "type": "application",
  "properties": {"domain": "x", "actions": []}
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].code" includes "value.name.characters"
jsonpath "$.errors[*].code" includes "securite.privilege.actions.required"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "p-{{newUuid}}",
  "description": "preuve",
  "type": "wildcard",
  "properties": {"pattern": "preuve:read"}
}
HTTP 201
[Captures]
pn: jsonpath "$.name"
v: jsonpath "$.version"
[Asserts]
jsonpath "$.permission" == "preuve:read"

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "{{pn}}",
  "type": "wildcard",
  "properties": {"pattern": "preuve:read"}
}
HTTP 409
[Asserts]
jsonpath "$.status" == 409

DELETE {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
