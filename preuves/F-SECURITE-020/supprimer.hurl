# F-SECURITE-020 : supprimer un privilège : retiré des rôles qui l'avaient.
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

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "r20-{{newUuid}}",
  "name": "Role de preuve",
  "source": "local",
  "privileges": ["{{pn}}"],
  "roles": []
}
HTTP 201
[Captures]
rid: jsonpath "$.id"

DELETE {{base}}/api/v1/security/privileges/{{pn}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/security/roles/{{rid}}
HTTP 200
[Asserts]
jsonpath "$.privileges" not includes "{{pn}}"

DELETE {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
