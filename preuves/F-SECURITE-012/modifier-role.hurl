# F-SECURITE-012 : modifier un rôle ; un rôle ne se contient pas lui-même, même par un autre ; intégré en lecture seule.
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

PUT {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "{{rid}}",
  "name": "Role modifié",
  "description": "preuve",
  "privileges": ["demo-all-read"],
  "roles": ["demo-dev"],
  "version": {{v}}
}
HTTP 200
[Asserts]
jsonpath "$.name" == "Role modifié"
jsonpath "$.roles" includes "demo-dev"

PUT {{base}}/api/v1/security/roles/demo-dev
X-XSRF-TOKEN: {{xsrf}}
{
  "id": "demo-dev",
  "name": "Developers",
  "description": "Deploy and read",
  "privileges": ["demo-deploy"],
  "roles": ["hangar-anonymous", "{{rid}}"],
  "version": 0
}
HTTP 400
[Asserts]
jsonpath "$.errors[0].code" == "securite.role.roles.cycle"

DELETE {{base}}/api/v1/security/roles/hangar-admin
X-XSRF-TOKEN: {{xsrf}}
HTTP 409
[Asserts]
jsonpath "$.code" == "securite.role.built-in"

DELETE {{base}}/api/v1/security/roles/{{rid}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0
