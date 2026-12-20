# F-SECURITE-011 : créer un rôle ; contrôles (espaces, privilège et rôle inconnus) ; relu ; supprimé.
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

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "id": " espace",
  "name": "",
  "source": "local",
  "privileges": [],
  "roles": []
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].code" includes "value.spaces"
jsonpath "$.errors[*].field" includes "name"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "r-x-{{newUuid}}",
  "name": "X",
  "source": "local",
  "privileges": ["privilege-inconnu"],
  "roles": ["role-inconnu"]
}
HTTP 400
[Asserts]
jsonpath "$.errors[*].code" includes "securite.role.privileges.unknown"
jsonpath "$.errors[*].code" includes "securite.role.roles.unknown"

POST {{base}}/api/v1/security/roles
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "r-{{newUuid}}",
  "name": "Role de preuve",
  "description": "preuve",
  "source": "local",
  "privileges": ["demo-deploy"],
  "roles": []
}
HTTP 201
[Captures]
rid: jsonpath "$.id"
v: jsonpath "$.version"
[Asserts]
jsonpath "$.builtIn" == false

GET {{base}}/api/v1/security/roles/{{rid}}
HTTP 200
[Asserts]
jsonpath "$.privileges" includes "demo-deploy"

DELETE {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
