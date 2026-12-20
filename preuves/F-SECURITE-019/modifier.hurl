# F-SECURITE-019 : modifier un privilège (description, propriétés) ; intégré en lecture seule.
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

PUT {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "{{pn}}",
  "description": "changé",
  "properties": {"pattern": "preuve:*"},
  "version": {{v}}
}
HTTP 200
[Asserts]
jsonpath "$.description" == "changé"
jsonpath "$.permission" == "preuve:*"

GET {{base}}/api/v1/security/privileges?size=100
HTTP 200
[Captures]
integre: jsonpath "$.items[?(@.builtIn==true)].name" nth 0

DELETE {{base}}/api/v1/security/privileges/{{integre}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.status" == 409

DELETE {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
