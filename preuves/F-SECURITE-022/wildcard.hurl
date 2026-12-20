# F-SECURITE-022 : type Wildcard : le motif est la permission ; il accorde ce qu'il couvre (bob a *:read : lecture des
# utilisateurs permise, création refusée).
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

DELETE {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

POST {{base}}/api/v1/session
{
  "username": "bob",
  "password": "demo-bob-2026"
}
HTTP 200
[Asserts]
jsonpath "$.userId" == "bob"

GET {{base}}/api/v1/security/users?source=local
HTTP 200
[Asserts]
jsonpath "$.items" count > 0

POST {{base}}/api/v1/security/privileges
X-XSRF-TOKEN: {{xsrf}}
{
  "name": "b-{{newUuid}}",
  "type": "wildcard",
  "properties": {"pattern": "x:read"}
}
HTTP 403
[Asserts]
jsonpath "$.code" == "auth.forbidden"
